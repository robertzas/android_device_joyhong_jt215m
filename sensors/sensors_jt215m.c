/*
 * Legacy sensors HAL module for the jt215m: the accelerometer (MiraMEMS DA2xx, kernel da280 driver
 * with CONFIG_DA280_INPUT) and the ambient light sensor (LRADC, kernel sun4i-lradc-light driver).
 * It reads the drivers' evdev nodes, which the hal_sensors_default domain may open, unlike IIO
 * sysfs. Wrapped for Android's AIDL multihal by LineageOS's
 * android.hardware.sensors@2.0-subhal-impl-1.0 (/vendor/etc/sensors/hals.conf).
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <math.h>
#include <poll.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#include <android/log.h>
#include <hardware/sensors.h>

#define LOG_TAG "sensors.jt215m"
#define ALOGI(...) __android_log_print(ANDROID_LOG_INFO, LOG_TAG, __VA_ARGS__)
#define ALOGE(...) __android_log_print(ANDROID_LOG_ERROR, LOG_TAG, __VA_ARGS__)

/* Chip counts per g (mainline da280: 14-bit, 4096 per g). */
#ifndef ACCEL_LSB_PER_G
#define ACCEL_LSB_PER_G 4096.0f
#endif
/* Android axis i = sign * chip axis (0 x, 1 y, 2 z): landscape-natural frame standing upright
 * reads +g on the chip's x axis (stock mir3da axis_data), Android wants +g on y. */
static const int kAxis[3] = {1, 0, 2};
static const float kSign[3] = {-1.0f, 1.0f, 1.0f};

/* LRADC reading (6 bits) -> lux, interpolated on a log scale between points. No lux meter: covered
 * = 0, a medium-dark room reads 3-4 (~8-15 lux, stock reported 2 * raw + 2), a phone torch on the
 * sensor 60. */
static const struct {
    int raw;
    float lux;
} kLux[] = {
        {0, 0.0f}, {1, 1.0f}, {2, 4.0f}, {4, 15.0f}, {63, 3000.0f},
};
#define LUX_POINTS (int)(sizeof(kLux) / sizeof(kLux[0]))

enum { S_ACCEL, S_LIGHT, S_COUNT };
#define HANDLE(s) ((s) + 1)
/* The LRADC flickers by one step at a steady light: a one-step change counts after this long. */
#define LIGHT_HOLD_NS 3000000000LL

static const struct sensor_t kSensors[S_COUNT] = {
        {
                .name = "MiraMEMS DA2xx 3-axis accelerometer",
                .vendor = "MiraMEMS",
                .version = 1,
                .handle = HANDLE(S_ACCEL),
                .type = SENSOR_TYPE_ACCELEROMETER,
                .maxRange = 2.0f * GRAVITY_EARTH,
                .resolution = GRAVITY_EARTH / ACCEL_LSB_PER_G,
                .power = 0.1f,
                .minDelay = 20000,
                .stringType = SENSOR_STRING_TYPE_ACCELEROMETER,
                .requiredPermission = "",
                .maxDelay = 1000000,
                .flags = SENSOR_FLAG_CONTINUOUS_MODE,
        },
        {
                .name = "LRADC ambient light sensor",
                .vendor = "Allwinner",
                .version = 1,
                .handle = HANDLE(S_LIGHT),
                .type = SENSOR_TYPE_LIGHT,
                .maxRange = 3000.0f,
                .resolution = 1.0f,
                .power = 0.01f,
                .minDelay = 250000,
                .stringType = SENSOR_STRING_TYPE_LIGHT,
                .requiredPermission = "",
                .maxDelay = 1000000,
                .flags = SENSOR_FLAG_ON_CHANGE_MODE,
        },
};

struct sens {
    int want_enabled;
    int64_t period_ns;
    int flush_pending;
    int fd;
    int have_sample;
    int raw[3];
    int64_t next_ns;
    int reported;
    int64_t off_since;
};

struct ctx {
    struct sensors_poll_device_1 dev;
    pthread_mutex_t lock;
    int wake[2];
    struct sens s[S_COUNT];
};

static int64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_BOOTTIME, &ts);
    return (int64_t)ts.tv_sec * 1000000000LL + ts.tv_nsec;
}

static void wake(struct ctx* c) {
    char b = 1;
    (void)!write(c->wake[1], &b, 1);
}

static int match(int which, const char* name, unsigned long props) {
    if (which == S_ACCEL)
        return (props & (1UL << INPUT_PROP_ACCELEROMETER)) && !strncmp(name, "da2", 3);
    return !strcmp(name, "sun4i-lradc-light");
}

static int open_input(int which) {
    DIR* d = opendir("/dev/input");
    struct dirent* e;
    int fd = -1;
    if (!d) return -1;
    while (fd < 0 && (e = readdir(d))) {
        char path[64], name[64] = "";
        unsigned long props = 0;
        if (strncmp(e->d_name, "event", 5)) continue;
        snprintf(path, sizeof(path), "/dev/input/%s", e->d_name);
        int f = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
        if (f < 0) continue;
        ioctl(f, EVIOCGNAME(sizeof(name) - 1), name);
        ioctl(f, EVIOCGPROP(sizeof(props)), &props);
        if (match(which, name, props)) {
            ALOGI("%s %s (%s)", kSensors[which].name, path, name);
            fd = f;
        } else {
            close(f);
        }
    }
    closedir(d);
    if (fd < 0) ALOGE("no input device for %s", kSensors[which].name);
    return fd;
}

static float lux_of(int raw) {
    if (raw <= kLux[0].raw) return kLux[0].lux;
    for (int i = 1; i < LUX_POINTS; i++) {
        if (raw <= kLux[i].raw) {
            float t = (float)(raw - kLux[i - 1].raw) / (float)(kLux[i].raw - kLux[i - 1].raw);
            float lo = logf(kLux[i - 1].lux + 1.0f), hi = logf(kLux[i].lux + 1.0f);
            return expf(lo + (hi - lo) * t) - 1.0f;
        }
    }
    return kLux[LUX_POINTS - 1].lux;
}

static void drain(struct sens* s, int which) {
    struct input_event ev[16];
    ssize_t n;
    while ((n = read(s->fd, ev, sizeof(ev))) > 0) {
        for (size_t i = 0; i < (size_t)n / sizeof(ev[0]); i++) {
            if (ev[i].type == EV_ABS && which == S_ACCEL && ev[i].code <= ABS_Z) {
                s->raw[ev[i].code] = ev[i].value;
            } else if (ev[i].type == EV_ABS && which == S_LIGHT && ev[i].code == ABS_MISC) {
                if (ev[i].value != s->raw[0]) s->off_since = now_ns();
                s->raw[0] = ev[i].value;
            } else if (ev[i].type == EV_SYN && ev[i].code == SYN_REPORT) {
                s->have_sample = 1;
            }
        }
    }
}

static void open_sensor(struct sens* s, int which, int64_t period) {
    s->fd = open_input(which);
    s->have_sample = 0;
    s->next_ns = now_ns() + period;
    if (s->fd >= 0 && which == S_LIGHT) {
        struct input_absinfo abs;
        if (!ioctl(s->fd, EVIOCGABS(ABS_MISC), &abs)) {
            s->raw[0] = abs.value;
            s->have_sample = 1;
            s->reported = -2;
            s->next_ns = now_ns();
        }
    }
}

static int emit(struct sens* s, int which, sensors_event_t* data, int64_t t) {
    memset(data, 0, sizeof(*data));
    data->version = sizeof(*data);
    data->sensor = HANDLE(which);
    data->type = kSensors[which].type;
    data->timestamp = t;
    if (which == S_ACCEL) {
        for (int i = 0; i < 3; i++)
            data->data[i] = kSign[i] * s->raw[kAxis[i]] * (GRAVITY_EARTH / ACCEL_LSB_PER_G);
        data->acceleration.status = SENSOR_STATUS_ACCURACY_HIGH;
    } else {
        s->reported = s->raw[0];
        data->light = lux_of(s->raw[0]);
    }
    return 1;
}

static int dev_poll(struct sensors_poll_device_t* d, sensors_event_t* data, int count) {
    struct ctx* c = (struct ctx*)d;
    if (count < 1) return 0;
    for (;;) {
        int enabled[S_COUNT];
        int64_t period[S_COUNT];
        pthread_mutex_lock(&c->lock);
        for (int w = 0; w < S_COUNT; w++) {
            if (c->s[w].flush_pending) {
                c->s[w].flush_pending--;
                pthread_mutex_unlock(&c->lock);
                memset(data, 0, sizeof(*data));
                data->version = META_DATA_VERSION;
                data->type = SENSOR_TYPE_META_DATA;
                data->meta_data.what = META_DATA_FLUSH_COMPLETE;
                data->meta_data.sensor = HANDLE(w);
                return 1;
            }
            enabled[w] = c->s[w].want_enabled;
            period[w] = c->s[w].period_ns;
        }
        pthread_mutex_unlock(&c->lock);

        int64_t t = now_ns();
        int timeout = -1;
        struct pollfd p[1 + S_COUNT] = {{.fd = c->wake[0], .events = POLLIN}};
        int np = 1, slot[S_COUNT];
        for (int w = 0; w < S_COUNT; w++) {
            struct sens* s = &c->s[w];
            slot[w] = -1;
            if (enabled[w] && s->fd < 0) {
                open_sensor(s, w, period[w]);
            } else if (!enabled[w] && s->fd >= 0) {
                close(s->fd);
                s->fd = -1;
            }
            if (s->fd < 0) {
                if (enabled[w] && (timeout < 0 || timeout > 1000)) timeout = 1000; /* retry */
                continue;
            }
            int ready = s->have_sample;
            int64_t hold_left = 0;
            if (w == S_LIGHT) {
                int step = abs(s->raw[0] - s->reported);
                if (step == 1) hold_left = s->off_since + LIGHT_HOLD_NS - t;
                ready = ready && step && hold_left <= 0;
            }
            if (ready && t >= s->next_ns) {
                s->next_ns = (t - s->next_ns > period[w] ? t : s->next_ns) + period[w];
                return emit(s, w, data, t);
            }
            if (ready || w == S_ACCEL || hold_left > 0) {
                int64_t left = ready ? s->next_ns - t : hold_left > 0 ? hold_left : period[w];
                int ms = left > 0 ? (int)((left + 999999) / 1000000) : 0;
                if (timeout < 0 || ms < timeout) timeout = ms;
            }
            slot[w] = np;
            p[np++] = (struct pollfd){.fd = s->fd, .events = POLLIN};
        }

        int r = poll(p, np, timeout);
        if (r <= 0) continue;
        if (p[0].revents & POLLIN) {
            char b[16];
            (void)!read(c->wake[0], b, sizeof(b));
        }
        for (int w = 0; w < S_COUNT; w++) {
            struct sens* s = &c->s[w];
            if (slot[w] < 0) continue;
            if (p[slot[w]].revents & POLLIN) drain(s, w);
            if (p[slot[w]].revents & (POLLERR | POLLHUP)) {
                close(s->fd);
                s->fd = -1;
            }
        }
    }
}

static int which_of(int handle) {
    return handle >= HANDLE(0) && handle < HANDLE(S_COUNT) ? handle - 1 : -1;
}

static int dev_activate(struct sensors_poll_device_t* d, int handle, int enabled) {
    struct ctx* c = (struct ctx*)d;
    int w = which_of(handle);
    if (w < 0) return -EINVAL;
    pthread_mutex_lock(&c->lock);
    c->s[w].want_enabled = !!enabled;
    pthread_mutex_unlock(&c->lock);
    wake(c);
    return 0;
}

static int dev_set_delay(struct sensors_poll_device_t* d, int handle, int64_t ns) {
    struct ctx* c = (struct ctx*)d;
    int w = which_of(handle);
    if (w < 0) return -EINVAL;
    int64_t lo = kSensors[w].minDelay * 1000LL, hi = kSensors[w].maxDelay * 1000LL;
    if (ns < lo) ns = lo;
    if (ns > hi) ns = hi;
    pthread_mutex_lock(&c->lock);
    c->s[w].period_ns = ns;
    pthread_mutex_unlock(&c->lock);
    wake(c);
    return 0;
}

static int dev_batch(struct sensors_poll_device_1* d, int handle, int flags, int64_t period_ns,
                     int64_t timeout) {
    (void)flags;
    (void)timeout;
    return dev_set_delay((struct sensors_poll_device_t*)d, handle, period_ns);
}

static int dev_flush(struct sensors_poll_device_1* d, int handle) {
    struct ctx* c = (struct ctx*)d;
    int w = which_of(handle);
    if (w < 0) return -EINVAL;
    pthread_mutex_lock(&c->lock);
    c->s[w].flush_pending++;
    pthread_mutex_unlock(&c->lock);
    wake(c);
    return 0;
}

static int dev_close(struct hw_device_t* d) {
    struct ctx* c = (struct ctx*)d;
    for (int w = 0; w < S_COUNT; w++)
        if (c->s[w].fd >= 0) close(c->s[w].fd);
    close(c->wake[0]);
    close(c->wake[1]);
    free(c);
    return 0;
}

static int module_open(const struct hw_module_t* m, const char* id, struct hw_device_t** out) {
    if (strcmp(id, SENSORS_HARDWARE_POLL)) return -EINVAL;
    struct ctx* c = calloc(1, sizeof(*c));
    if (!c) return -ENOMEM;
    if (pipe2(c->wake, O_NONBLOCK | O_CLOEXEC)) {
        free(c);
        return -errno;
    }
    pthread_mutex_init(&c->lock, NULL);
    for (int w = 0; w < S_COUNT; w++) {
        c->s[w].fd = -1;
        c->s[w].period_ns = 200000000LL;
    }
    c->s[S_LIGHT].reported = -2;
    c->dev.common.tag = HARDWARE_DEVICE_TAG;
    c->dev.common.version = SENSORS_DEVICE_API_VERSION_1_3;
    c->dev.common.module = (struct hw_module_t*)m;
    c->dev.common.close = dev_close;
    c->dev.activate = dev_activate;
    c->dev.setDelay = dev_set_delay;
    c->dev.poll = dev_poll;
    c->dev.batch = dev_batch;
    c->dev.flush = dev_flush;
    *out = &c->dev.common;
    return 0;
}

static int get_sensors_list(struct sensors_module_t* m, struct sensor_t const** list) {
    (void)m;
    *list = kSensors;
    return S_COUNT;
}

static struct hw_module_methods_t methods = {.open = module_open};

__attribute__((visibility("default"))) struct sensors_module_t HAL_MODULE_INFO_SYM = {
        .common =
                {
                        .tag = HARDWARE_MODULE_TAG,
                        .module_api_version = SENSORS_MODULE_API_VERSION_0_1,
                        .hal_api_version = HARDWARE_HAL_API_VERSION,
                        .id = SENSORS_HARDWARE_MODULE_ID,
                        .name = "jt215m sensors",
                        .author = "jt215m port",
                        .methods = &methods,
                },
        .get_sensors_list = get_sensors_list,
};
