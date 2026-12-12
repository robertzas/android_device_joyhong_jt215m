# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0

LOCAL_PATH := device/joyhong/jt215m

PRODUCT_CHARACTERISTICS := tablet
PRODUCT_AAPT_CONFIG := normal
PRODUCT_AAPT_PREF_CONFIG := hdpi
TARGET_SCREEN_WIDTH := 1920
TARGET_SCREEN_HEIGHT := 1080

PRODUCT_USE_DYNAMIC_PARTITIONS := true

# ART heap limits for 2 GiB (stock: 128m/256m). Without them ART's defaults cap every heap at
# 16 MiB and system_server dies with OutOfMemoryError (P9.6 run 16).
$(call inherit-product, frameworks/native/build/tablet-10in-xhdpi-2048-dalvik-heap.mk)

# Soong analysis of the whole tree needs more than the build host's 32 GB: skip the Qualcomm
# trees (device/google and hardware/google stay: platform_testing and Lineage's
# power-libperfmgr depend on cuttlefish and hardware/google/interfaces).
PRODUCT_SOURCE_ROOT_DIRS += \
    -hardware/qcom-caf \
    -hardware/qcom \
    -vendor/qcom
PRODUCT_BUILD_SUPER_PARTITION := false

# Framework config for the SystemUI-free kiosk image (no wallpaper wait at boot; light sensor
# auto-brightness, on by default).
PRODUCT_PACKAGES += \
    FrameworkResJt215m \
    SettingsProviderJt215m

# Graphics (SPEC P9.5): drm_hwcomposer (HWC3) on the sun4i display, minigbm gralloc, ANGLE for
# GLES on our Mesa PowerVR Vulkan driver (prebuilts/, scripts/jt215m-gpu-prebuilts.sh).
# SwiftShader (vulkan.pastel) stays installed: ro.hardware.vulkan=pastel switches back.
PRODUCT_PACKAGES += \
    com.android.hardware.graphics.composer.drm_hwcomposer \
    android.hardware.graphics.allocator-service.minigbm \
    mapper.minigbm \
    libEGL_angle \
    libGLESv1_CM_angle \
    libGLESv2_angle \
    vulkan.powervr \
    vulkan.pastel
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/prebuilts/firmware/rogue_22.102.54.38_v1.fw:$(TARGET_COPY_OUT_VENDOR)/firmware/powervr/rogue_22.102.54.38_v1.fw
PRODUCT_VENDOR_PROPERTIES += \
    ro.hardware.egl=angle \
    ro.hardware.vulkan=powervr \
    ro.opengles.version=196610 \
    ro.sf.lcd_density=230
PRODUCT_REQUIRES_INSECURE_EXECMEM_FOR_SWIFTSHADER := true
# SurfaceFlinger's boot-time shader priming JIT-compiles SwiftShader pipelines (LLVM) on the
# A53s for minutes; every RenderEngine call waits behind it (SystemUI startup ANRs, system_server
# watchdog in bootFinished, P9.6 run 16). As on cuttlefish; revisit with the GPU.
PRODUCT_SYSTEM_EXT_PROPERTIES += \
    service.sf.prime_shader_cache=0
# Input/ANR timeouts x3 (as cuttlefish's software-rendered configs): the first frames of each
# app take seconds on SwiftShader, and the setup wizard was killed by input ANRs before its
# first frame (P9.6 run 20). Back to 1 with the GPU.
PRODUCT_VENDOR_PROPERTIES += \
    ro.hw_timeout_multiplier=3
PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.vulkan.level-0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.level.xml \
    frameworks/native/data/etc/android.hardware.vulkan.version-1_1.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.vulkan.version.xml

# Wi-Fi/BT: AIC8800D80 SDIO (SPEC P9.3); modules built by scripts/build-aic8800-mainline.sh --android
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/prebuilts/modules/aic8800_bsp.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/aic8800_bsp.ko \
    $(LOCAL_PATH)/prebuilts/modules/aic8800_fdrv.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/aic8800_fdrv.ko \
    $(LOCAL_PATH)/prebuilts/modules/aic8800_btlpm.ko:$(TARGET_COPY_OUT_VENDOR)/lib/modules/aic8800_btlpm.ko \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/aic_powerlimit_8800d80.txt:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/aic_powerlimit_8800d80.txt \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/aic_userconfig_8800d80.txt:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/aic_userconfig_8800d80.txt \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fmacfw_8800d80_h_u02.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fmacfw_8800d80_h_u02.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fmacfw_8800d80_h_u02_ipc.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fmacfw_8800d80_h_u02_ipc.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fmacfw_8800d80_u02.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fmacfw_8800d80_u02.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fmacfw_8800d80_u02_ipc.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fmacfw_8800d80_u02_ipc.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fmacfwbt_8800d80_h_u02.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fmacfwbt_8800d80_h_u02.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fmacfwbt_8800d80_u02.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fmacfwbt_8800d80_u02.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fw_adid_8800d80_u02.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fw_adid_8800d80_u02.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fw_patch_8800d80_u02.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fw_patch_8800d80_u02.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fw_patch_8800d80_u02_ext0.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fw_patch_8800d80_u02_ext0.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fw_patch_8800d80_u04.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fw_patch_8800d80_u04.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fw_patch_table_8800d80_u02.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fw_patch_table_8800d80_u02.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/fw_patch_table_8800d80_u04.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/fw_patch_table_8800d80_u04.bin \
    $(LOCAL_PATH)/prebuilts/firmware/aic8800d80/lmacfw_rf_8800d80_u02.bin:$(TARGET_COPY_OUT_VENDOR)/firmware/aic8800d80/lmacfw_rf_8800d80_u02.bin
# Wi-Fi without a vendor HAL: wificond + this supplicant (init.jt215m.rc). Without a soong run,
# scripts/los-minimal.sh adds these to the kiosk vendor image (kiosk/vendor-extra.txt).
PRODUCT_PACKAGES += \
    wpa_supplicant
PRODUCT_COPY_FILES += \
    external/wpa_supplicant_8/wpa_supplicant/wpa_supplicant_template.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant.conf \
    $(LOCAL_PATH)/configs/wifi/wpa_supplicant_overlay.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant_overlay.conf \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml
# Bluetooth: AIC8800 H4 on ttyS0 (patch loaded by aic8800_bsp), AOSP default AIDL HAL on its serial
# path; line settings and the property in init.jt215m.rc, node owner in ueventd.rc.
PRODUCT_PACKAGES += \
    android.hardware.bluetooth-service.default
# Without these the stack runs only GATT + HearingAid: paired headphones get no media audio.
PRODUCT_VENDOR_PROPERTIES += \
    bluetooth.profile.a2dp.source.enabled=true \
    bluetooth.profile.avrcp.target.enabled=true \
    bluetooth.profile.hfp.ag.enabled=true
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/ueventd.jt215m.rc:$(TARGET_COPY_OUT_VENDOR)/etc/ueventd.rc \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth_le.xml

# Health: battery-less mains device, the example service reports what sysfs has.
PRODUCT_PACKAGES += \
    android.hardware.health-service.example

# No TEE on this board: software KeyMint (+ SecureClock, SharedSecret) and Gatekeeper, as on
# cuttlefish. keystore2 aborts without a KeyMint at the TEE security level (P9.6 run 7).
PRODUCT_PACKAGES += \
    com.android.hardware.keymint.rust_nonsecure \
    com.android.hardware.gatekeeper.nonsecure

# Power and audio: AOSP's example HALs (APEXes, as on cuttlefish) until our own (SPEC P9.4,
# §10). system_server dies without a Power HAL (HintManagerService) and audioserver crashes
# without an audio HAL (P9.6 run 9).
PRODUCT_PACKAGES += \
    com.android.hardware.power \
    com.android.hardware.audio
$(call inherit-product, hardware/interfaces/audio/aidl/default/audio_effects.mk)
# The example HAL creates its modules from audio_policy_configuration.xml; without one it
# registers no IModule and audioserver waits forever (P9.6 run 11). AOSP's generic set:
# primary (speaker, built-in mic) + r_submix, plus bluetooth (declared in its VINTF).
AUDIO_POLICY_CONFIG := frameworks/av/services/audiopolicy/config
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/audio/audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_configuration.xml \
    $(AUDIO_POLICY_CONFIG)/primary_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/primary_audio_policy_configuration.xml \
    $(AUDIO_POLICY_CONFIG)/bluetooth_audio_policy_configuration_7_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/bluetooth_audio_policy_configuration_7_0.xml \
    $(AUDIO_POLICY_CONFIG)/r_submix_audio_policy_configuration.xml:$(TARGET_COPY_OUT_VENDOR)/etc/r_submix_audio_policy_configuration.xml \
    $(AUDIO_POLICY_CONFIG)/audio_policy_volumes.xml:$(TARGET_COPY_OUT_VENDOR)/etc/audio_policy_volumes.xml \
    $(AUDIO_POLICY_CONFIG)/default_volume_tables.xml:$(TARGET_COPY_OUT_VENDOR)/etc/default_volume_tables.xml \
    $(AUDIO_POLICY_CONFIG)/surround_sound_configuration_5_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/surround_sound_configuration_5_0.xml

# Boot (SPEC P9.6): one ramdisk as in a header v2 boot.img (stock U-Boot), so the first-stage
# fstab goes into the generic ramdisk; kexec boots it with androidboot.hardware=jt215m.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/fstab.jt215m:$(TARGET_COPY_OUT_RAMDISK)/fstab.jt215m \
    $(LOCAL_PATH)/rootdir/etc/fstab.jt215m:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.jt215m \
    $(LOCAL_PATH)/rootdir/etc/init.jt215m.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.jt215m.rc

# Dev builds (scripts/build.sh sets WITH_ADB_INSECURE): the UDC name for adb, adb root, and a
# boot watchdog that saves logs to /metadata/jt215m-debug and reboots a boot that has not
# completed after 300 s.
ifeq ($(WITH_ADB_INSECURE),true)
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/rootdir/etc/jt215m-bootwatch.sh:$(TARGET_COPY_OUT_SYSTEM)/etc/jt215m-bootwatch.sh \
    $(LOCAL_PATH)/rootdir/etc/init/jt215m-bootwatch.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/jt215m-bootwatch.rc \
    $(LOCAL_PATH)/rootdir/etc/init/jt215m-udc.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/jt215m-udc.rc \
    $(LOCAL_PATH)/rootdir/etc/init/jt215m-adbroot.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/jt215m-adbroot.rc
# Kiosk (PROGRESS task 4): starts Dearth once booted; su domain, so dev builds only for now.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/kiosk/jt215m-kiosk.sh:$(TARGET_COPY_OUT_SYSTEM)/etc/jt215m-kiosk.sh \
    $(LOCAL_PATH)/kiosk/jt215m-kiosk.rc:$(TARGET_COPY_OUT_SYSTEM)/etc/init/jt215m-kiosk.rc
endif

# Touchscreen (HID over I2C 2575:0001), as in the stage-1 tree.
PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/idc/Vendor_2575_Product_0001.idc:$(TARGET_COPY_OUT_VENDOR)/usr/idc/Vendor_2575_Product_0001.idc

PRODUCT_COPY_FILES += \
    $(LOCAL_PATH)/configs/permissions/jt215m_core_hardware.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/jt215m_core_hardware.xml \
    frameworks/native/data/etc/android.software.freeform_window_management.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.software.freeform_window_management.xml
