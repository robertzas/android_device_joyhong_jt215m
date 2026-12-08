/*
 * Legacy sensors HAL module for the jt215m accelerometer (MiraMEMS DA2xx, kernel da280 driver
 * with CONFIG_DA280_INPUT). It reads the driver's evdev node, which the hal_sensors_default
 * domain may open, unlike IIO sysfs. Wrapped for Android's AIDL multihal by LineageOS's
 * android.hardware.sensors@2.0-subhal-impl-1.0 (/vendor/etc/sensors/hals.conf).
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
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

#define HANDLE_ACCEL 1
#define MIN_DELAY_US 20000
#define MAX_DELAY_US 1000000

static const struct sensor_t kSensors[] = {{
        .name = "MiraMEMS DA2xx 3-axis accelerometer",
        .vendor = "MiraMEMS",
        .version = 1,
        .handle = HANDLE_ACCEL,
        .type = SENSOR_TYPE_ACCELEROMETER,
        .maxRange = 2.0f * GRAVITY_EARTH,
        .resolution = GRAVITY_EARTH / ACCEL_LSB_PER_G,
        .power = 0.1f,
        .minDelay = MIN_DELAY_US,
        .fifoReservedEventCount = 0,
        .fifoMaxEventCount = 0,
        .stringType = SENSOR_STRING_TYPE_ACCELEROMETER,
        .requiredPermission = "",
        .maxDelay = MAX_DELAY_US,
        .flags = SENSOR_FLAG_CONTINUOUS_MODE,
}};

struct ctx {
    struct sensors_poll_device_1 dev;
    pthread_mutex_t lock;
    int want_enabled;
    int64_t period_ns;
    int flush_pending;
    int wake[2];
    int fd;
    int have_sample;
    int raw[3];
    int64_t next_ns;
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

static int open_accel(void) {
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
        if ((props & (1UL << INPUT_PROP_ACCELEROMETER)) && !strncmp(name, "da2", 3)) {
            ALOGI("accelerometer %s (%s)", path, name);
            fd = f;
        } else {
            close(f);
        }
    }
    closedir(d);
    if (fd < 0) ALOGE("no da2xx accelerometer input device");
    return fd;
}

static void drain(struct ctx* c) {
    struct input_event ev[16];
    ssize_t n;
    while ((n = read(c->fd, ev, sizeof(ev))) > 0) {
        for (size_t i = 0; i < (size_t)n / sizeof(ev[0]); i++) {
            if (ev[i].type == EV_ABS && ev[i].code <= ABS_Z)
                c->raw[ev[i].code] = ev[i].value;
            else if (ev[i].type == EV_SYN && ev[i].code == SYN_REPORT)
                c->have_sample = 1;
        }
    }
}

static int dev_poll(struct sensors_poll_device_t* d, sensors_event_t* data, int count) {
    struct ctx* c = (struct ctx*)d;
    if (count < 1) return 0;
    for (;;) {
        pthread_mutex_lock(&c->lock);
        int enabled = c->want_enabled;
        int64_t period = c->period_ns;
        if (c->flush_pending) {
            c->flush_pending--;
            pthread_mutex_unlock(&c->lock);
            memset(data, 0, sizeof(*data));
            data->version = META_DATA_VERSION;
            data->type = SENSOR_TYPE_META_DATA;
            data->meta_data.what = META_DATA_FLUSH_COMPLETE;
            data->meta_data.sensor = HANDLE_ACCEL;
            return 1;
        }
        pthread_mutex_unlock(&c->lock);

        if (enabled && c->fd < 0) {
            c->fd = open_accel();
            c->have_sample = 0;
            c->next_ns = now_ns() + period;
        } else if (!enabled && c->fd >= 0) {
            close(c->fd);
            c->fd = -1;
        }

        int64_t t = now_ns();
        if (c->fd >= 0 && c->have_sample && t >= c->next_ns) {
            c->next_ns = (t - c->next_ns > period ? t : c->next_ns) + period;
            memset(data, 0, sizeof(*data));
            data->version = sizeof(*data);
            data->sensor = HANDLE_ACCEL;
            data->type = SENSOR_TYPE_ACCELEROMETER;
            data->timestamp = t;
            for (int i = 0; i < 3; i++)
                data->data[i] = kSign[i] * c->raw[kAxis[i]] * (GRAVITY_EARTH / ACCEL_LSB_PER_G);
            data->acceleration.status = SENSOR_STATUS_ACCURACY_HIGH;
            return 1;
        }

        struct pollfd p[2] = {{.fd = c->wake[0], .events = POLLIN}, {.fd = c->fd, .events = POLLIN}};
        int timeout = -1;
        if (c->fd >= 0) {
            int64_t left = c->have_sample ? c->next_ns - t : period;
            timeout = left > 0 ? (int)((left + 999999) / 1000000) : 0;
        } else if (enabled) {
            timeout = 1000; /* device not found yet: retry */
        }
        int r = poll(p, c->fd >= 0 ? 2 : 1, timeout);
        if (r > 0 && (p[0].revents & POLLIN)) {
            char b[16];
            (void)!read(c->wake[0], b, sizeof(b));
        }
        if (c->fd >= 0 && r > 0 && (p[1].revents & POLLIN)) drain(c);
        if (c->fd >= 0 && r > 0 && (p[1].revents & (POLLERR | POLLHUP))) {
            close(c->fd);
            c->fd = -1;
        }
    }
}

static int dev_activate(struct sensors_poll_device_t* d, int handle, int enabled) {
    struct ctx* c = (struct ctx*)d;
    if (handle != HANDLE_ACCEL) return -EINVAL;
    pthread_mutex_lock(&c->lock);
    c->want_enabled = !!enabled;
    pthread_mutex_unlock(&c->lock);
    wake(c);
    return 0;
}

static int dev_set_delay(struct sensors_poll_device_t* d, int handle, int64_t ns) {
    struct ctx* c = (struct ctx*)d;
    if (handle != HANDLE_ACCEL) return -EINVAL;
    if (ns < MIN_DELAY_US * 1000LL) ns = MIN_DELAY_US * 1000LL;
    if (ns > MAX_DELAY_US * 1000LL) ns = MAX_DELAY_US * 1000LL;
    pthread_mutex_lock(&c->lock);
    c->period_ns = ns;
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
    if (handle != HANDLE_ACCEL) return -EINVAL;
    pthread_mutex_lock(&c->lock);
    c->flush_pending++;
    pthread_mutex_unlock(&c->lock);
    wake(c);
    return 0;
}

static int dev_close(struct hw_device_t* d) {
    struct ctx* c = (struct ctx*)d;
    if (c->fd >= 0) close(c->fd);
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
    c->fd = -1;
    c->period_ns = 200000000LL;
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
    return sizeof(kSensors) / sizeof(kSensors[0]);
}

static struct hw_module_methods_t methods = {.open = module_open};

__attribute__((visibility("default"))) struct sensors_module_t HAL_MODULE_INFO_SYM = {
        .common =
                {
                        .tag = HARDWARE_MODULE_TAG,
                        .module_api_version = SENSORS_MODULE_API_VERSION_0_1,
                        .hal_api_version = HARDWARE_HAL_API_VERSION,
                        .id = SENSORS_HARDWARE_MODULE_ID,
                        .name = "jt215m accelerometer",
                        .author = "jt215m port",
                        .methods = &methods,
                },
        .get_sensors_list = get_sensors_list,
};
