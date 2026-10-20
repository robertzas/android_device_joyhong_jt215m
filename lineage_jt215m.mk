# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# JT215M-H01 photo frame (Allwinner A133), Track B (SPEC Phase 9): Android 17 on the mainline
# kernel with an open vendor stack built from source, no stock blobs.

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)
$(call inherit-product, device/joyhong/jt215m/device.mk)
$(call inherit-product, vendor/lineage/config/common_full_tablet_wifionly.mk)

PRODUCT_NAME := lineage_jt215m
PRODUCT_DEVICE := jt215m
PRODUCT_BRAND := Joyhong
PRODUCT_MODEL := JT215M-H01
PRODUCT_MANUFACTURER := Joyhong
