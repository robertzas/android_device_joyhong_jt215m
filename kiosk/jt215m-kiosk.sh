#!/system/bin/sh
# Kiosk (PROGRESS task 4): the image carries no SystemUI, launcher or setup wizard
# (JT215M_KIOSK_STRIP in lineage_jt215m.mk), so home is Settings' FallbackHome and Dearth,
# which has no CATEGORY_HOME activity, is started directly. Runs once per boot; with "watch" it
# is the watchdog that brings Dearth back (jt215m-kiosk.rc).
focused() { dumpsys window displays 2>/dev/null | grep -q 'mCurrentFocus=.*app.dearth'; }
if [ "$1" = watch ]; then
    # Every 5 s: Dearth's process must exist; every 30 s: Dearth must hold the focus. Two misses
    # in a row (10 s without the process, 30-60 s without the focus) start it again. A gate or bench sets debug.jt215m.kiosk.pause=1 while it drives
    # the app (scripts/dearth-ab.sh, p96-dearth.sh), and nothing happens while Dearth is not
    # installed (reinstalls).
    n=0
    miss=0
    while :; do
        sleep 5
        n=$((n + 1))
        if [ "$(getprop debug.jt215m.kiosk.pause)" = 1 ]; then miss=0; continue; fi
        if pidof app.dearth >/dev/null; then
            [ $((n % 6)) = 0 ] || continue
            focused && { miss=0; continue; }
        fi
        miss=$((miss + 1))
        [ $miss -ge 2 ] || continue
        miss=0
        pm path app.dearth >/dev/null 2>&1 || continue
        log -t jt215m_kiosk "Dearth not in front, starting it"
        am start -n app.dearth/.MainActivity >/dev/null 2>&1
    done
fi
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
# Packages a kiosk never uses that live inside APEXes or are needed by the build (hop 16).
off=$(pm list packages -d 2>/dev/null)
for p in com.android.statementservice com.android.rkpdapp com.android.adservices.api \
    com.android.ondevicepersonalization.services com.android.federatedcompute.services \
    org.lineageos.lineageparts com.android.localtransport org.protonaosp.deviceconfig \
    com.android.providers.contacts com.android.providers.userdictionary \
    com.android.providers.blockednumber com.android.healthconnect.controller; do
    case "$off" in *"package:$p"*) ;; *) pm disable "$p" >/dev/null 2>&1 ;; esac
done
pm path app.dearth >/dev/null 2>&1 || exit 0
for i in 1 2 3 4 5 6 7 8 ; do
    am start -n app.dearth/.MainActivity >/dev/null 2>&1
    sleep 4
    focused && break
    am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS >/dev/null 2>&1
done
