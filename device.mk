# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0

LOCAL_PATH := device/joyhong/jt215m

PRODUCT_CHARACTERISTICS := tablet
PRODUCT_AAPT_CONFIG := normal
PRODUCT_AAPT_PREF_CONFIG := hdpi
TARGET_SCREEN_WIDTH := 1920
TARGET_SCREEN_HEIGHT := 1080

PRODUCT_USE_DYNAMIC_PARTITIONS := true

# Soong analysis of the whole tree needs more than the build host's 32 GB: skip trees this
# product never uses (Qualcomm, Pixel device trees; hardware/google stays: Lineage's
# power-libperfmgr imports its interfaces namespace).
PRODUCT_SOURCE_ROOT_DIRS += \
    -hardware/qcom-caf \
    -hardware/qcom \
    -vendor/qcom \
    -device/google
PRODUCT_BUILD_SUPER_PARTITION := false

# Graphics (SPEC P9.5): drm_hwcomposer (HWC3) on the sun4i display, minigbm gralloc, ANGLE for
# GLES. Vulkan is SwiftShader until the GE8300 renders whole frames (P9.0); then our Mesa PVR.
PRODUCT_PACKAGES += \
    com.android.hardware.graphics.composer.drm_hwcomposer \
    android.hardware.graphics.allocator-service.minigbm \
    mapper.minigbm \
    libEGL_angle \
    libGLESv1_CM_angle \
    libGLESv2_angle \
    vulkan.pastel
PRODUCT_VENDOR_PROPERTIES += \
    ro.hardware.egl=angle \
    ro.hardware.vulkan=pastel \
    ro.opengles.version=196610 \
    ro.sf.lcd_density=230
PRODUCT_REQUIRES_INSECURE_EXECMEM_FOR_SWIFTSHADER := true
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.vulkan.level-0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.level.xml \
    frameworks/native/data/etc/android.hardware.vulkan.version-1_1.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.version.xml

# Health: battery-less mains device, the example service reports what sysfs has.
PRODUCT_PACKAGES += \
    android.hardware.health-service.example

# Boot: fstab in the first-stage ramdisk and vendor (the kexec boot path is P9.6).
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/fstab.jt215m:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/first_stage_ramdisk/fstab.jt215m \
    $(LOCAL_PATH)/rootdir/etc/fstab.jt215m:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.jt215m \
    $(LOCAL_PATH)/rootdir/etc/init.jt215m.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.jt215m.rc

PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.software.freeform_window_management.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.freeform_window_management.xml
