# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0

DEVICE_PATH := device/joyhong/jt215m

# Allwinner A133: 4x Cortex-A53. 32-bit apps stay possible until the perf gate's apps are
# checked for arm64 builds (SPEC Phase 9 architecture).
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_VARIANT := cortex-a53
TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv8-a
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := cortex-a53

TARGET_BOARD_PLATFORM := sun50iw10
TARGET_BOOTLOADER_BOARD_NAME := jt215m
TARGET_NO_BOOTLOADER := true
TARGET_NO_RECOVERY := true

# The mainline kernel comes from scripts/build-mainline.sh --android and is booted by kexec
# from stock (SPEC P9.6); the build makes the ramdisk and the partition images only.
TARGET_NO_KERNEL := true
BOARD_USES_GENERIC_KERNEL_IMAGE := false
# GPU modules of that kernel (scripts/jt215m-gpu-prebuilts.sh), loaded by init.jt215m.rc.
BOARD_VENDOR_KERNEL_MODULES := $(wildcard $(DEVICE_PATH)/prebuilts/modules/*.ko)
BOARD_VENDOR_KERNEL_MODULES_OPTIONS_FILE := $(DEVICE_PATH)/configs/modules.options

# Partitions: stock's super (2 GiB, SPEC §3) with EROFS LZ4HC images.
BOARD_FLASH_BLOCK_SIZE := 4096
BOARD_SUPER_PARTITION_SIZE := 2147483648
BOARD_SUPER_PARTITION_GROUPS := jt215m_dynamic_partitions
BOARD_JT215M_DYNAMIC_PARTITIONS_PARTITION_LIST := system system_ext product vendor odm
BOARD_JT215M_DYNAMIC_PARTITIONS_SIZE := 2143289344
BOARD_USES_METADATA_PARTITION := true
TARGET_COPY_OUT_SYSTEM_EXT := system_ext
TARGET_COPY_OUT_PRODUCT := product
TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_ODM := odm
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_ODMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_EROFS_COMPRESSOR := lz4hc,9
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs
TARGET_USERIMAGES_USE_F2FS := true

# Development: no verified boot until P9.6 decides the boot path.
BOARD_AVB_ENABLE := false

TARGET_SCREEN_DENSITY := 230

DEVICE_MANIFEST_FILE := $(DEVICE_PATH)/manifest.xml

# SELinux (SPEC P9.6): board labels and rules for the minigbm/drm_hwcomposer/SwiftShader stack
BOARD_VENDOR_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy/vendor
