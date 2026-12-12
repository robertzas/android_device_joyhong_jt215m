#!/system/bin/sh
# Dev builds only (scripts/build.sh). No UART on the frame and USB adb may not come up, so
# 300 s after post-fs-data save the logs to /metadata (shared with stock, survives) and, if the
# boot has not completed, reboot: the SoC resets to stock, which keeps ramoops.
D=/metadata/jt215m-debug
# Flashed installs: a completed boot resets the stage-1 boot counter in media_data
# (frame_lineagos scripts/stage1/init: 3 started boots without one -> U-Boot fastboot).
(
    while [ "$(getprop sys.boot_completed)" != 1 ]; do sleep 5; done
    B=/dev/block/by-name/media_data
    [ -b $B ] && printf 0 | dd of=$B bs=16 count=1 conv=sync,notrunc 2>/dev/null
) &
sleep 300
rm -rf $D; mkdir -p $D
getprop > $D/getprop.txt
dmesg > $D/dmesg.txt
cat /proc/mounts > $D/mounts.txt
logcat -b all -d > $D/logcat.txt
ps -A -o PID,PPID,STAT,TIME,NAME,WCHAN > $D/ps.txt
ls /sys/class/udc > $D/usb.txt 2>&1
ls /config/usb_gadget/g1/configs/b.1 >> $D/usb.txt 2>&1
cat /config/usb_gadget/g1/UDC >> $D/usb.txt 2>&1
ls -l /dev/dri > $D/dri.txt 2>&1
timeout 20 dumpsys SurfaceFlinger > $D/surfaceflinger.txt 2>&1
sync
[ "$(getprop sys.boot_completed)" = 1 ] || setprop sys.powerctl reboot,jt215m-bootwatch
