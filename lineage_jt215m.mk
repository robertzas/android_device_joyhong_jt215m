# Copyright (C) 2026 The LineageOS Project
# SPDX-License-Identifier: Apache-2.0
#
# JT215M-H01 photo frame (Allwinner A133), Track B (SPEC Phase 9): Android 17 on the mainline
# kernel with an open vendor stack built from source, no stock blobs.

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base.mk)
$(call inherit-product, device/joyhong/jt215m/device.mk)
$(call inherit-product, vendor/lineage/config/common_full_tablet_wifionly.mk)

# Minimal kiosk image (PROGRESS task 4): only Dearth runs, so every app it does not need comes
# out: UI shells (SystemUI, launcher, setup wizard: home is Settings' FallbackHome), user apps,
# telephony (Wi-Fi only), printing, dreams, wallpaper pickers. Kept: framework providers,
# Settings, PackageInstaller, IntentResolver, NetworkStack, Shell, LatinIME (Dearth text input;
# tablet layouts at sw600dp+, split keyboard option).
# scripts/los-minimal.sh applies this list to an existing build (FACTS "Host build blocker").
JT215M_KIOSK_STRIP := \
    SystemUI Launcher3QuickStep Launcher3Overlay LineageSetupWizard ThemePicker AvatarPicker \
    QuickAccessWallet Seedvault Updater AudioFX EmergencyInfo AccessibilityMenu \
    LocalContactsBackup Profiles WAPPushManager SettingsIntelligence \
    Aperture ApertureLensLauncher Backgrounds Camelot Canvas DeskClock Etar ExactCalculator \
    Glimpse Jelly PhotoTable Recorder ThemesStub Twelve \
    TeleService TelephonyProvider MmsService SimAppDialog CalendarProvider ContactsPicker \
    BuiltInPrintService PrintSpooler PrintRecommendationService DocumentsUI DownloadProviderUi \
    DeviceAsWebcam DeviceDiagnostics DynamicSystemInstallationService E2eeContactKeysProvider \
    EyeDropper LiveWallpapersPicker ManagedProvisioning MtpService SoundPicker BasicDreams \
    BluetoothMidiService BookmarkProvider CameraExtensionsProxy EasterEgg HTMLViewer \
    SecureElement WallpaperBackup \
    CaptivePortalLogin CertInstaller CompanionDeviceManager PacProcessor ProxyHandler VpnDialogs \
    BackupRestoreConfirmation LocalTransport SharedStorageBackup PrivateSpace CredentialManager \
    BlockedNumberProvider ContactsProvider UserDictionaryProvider \
    LineageParts StatementService StorageManager SimpleDeviceConfig webview
PRODUCT_PACKAGES := $(filter-out $(JT215M_KIOSK_STRIP), $(PRODUCT_PACKAGES))
# Files scripts/los-minimal.sh also leaves out of the kiosk images (paths inside a partition):
# APEXes without boot classpath jars, init services nothing on a kiosk frame uses, and the WebView
# feature (declared without a provider, system_server dies at boot; ModuleMetadata must stay too). An APEX
# with boot classpath jars (nfcservices, devicelock, virt) needs a soong build: without one the
# zygote dies on the preopted boot image and SystemServiceRegistry (hop 16).
JT215M_KIOSK_STRIP_FILES := \
    apex/com.android.hardware.biometrics.fingerprint.virtual.apex \
    apex/com.android.apex.cts.shim.apex \
    etc/init/virtual_camera.hal.rc etc/init/profcollectd.rc \
    etc/permissions/android.software.webview.xml

PRODUCT_NAME := lineage_jt215m
PRODUCT_DEVICE := jt215m
PRODUCT_BRAND := Joyhong
PRODUCT_MODEL := JT215M-H01
PRODUCT_MANUFACTURER := Joyhong
