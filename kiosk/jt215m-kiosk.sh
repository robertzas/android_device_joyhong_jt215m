#!/system/bin/sh
# Kiosk (PROGRESS task 4): the image carries no SystemUI, launcher or setup wizard
# (JT215M_KIOSK_STRIP in lineage_jt215m.mk), so home is Settings' FallbackHome and Dearth,
# which has no CATEGORY_HOME activity, is started directly. Runs once per boot.
settings put secure user_setup_complete 1
settings put global device_provisioned 1
# Nothing may sit on top of Dearth: a kiosk frame has no UI to dismiss a dialog.
settings put global hide_error_dialogs 1
settings put global anr_show_background 0
# Dearth ships 32-bit libraries only: Android 17 puts a "deprecated ABI" dialog over it at every
# launch (AppWarnings), which the gate measured as a composed layer on top (hop 14).
setprop debug.wm.disable_deprecated_abi_dialog true
locksettings set-disabled true >/dev/null 2>&1
wm dismiss-keyguard >/dev/null 2>&1
# The panel stays on; Dearth draws its own screensaver.
svc power stayon true
settings put system screen_off_timeout 2147483647
settings put secure screensaver_enabled 0
# Benchmarks run muted (user, 2026-11-08).
media volume --stream 3 --set 0 >/dev/null 2>&1
pm path app.dearth >/dev/null 2>&1 || exit 0
for i in 1 2 3 4 5 6 7 8 ; do
    am start -n app.dearth/.MainActivity >/dev/null 2>&1
    sleep 4
    dumpsys window 2>/dev/null | grep -q 'mCurrentFocus=.*app.dearth' && break
    am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1
done
