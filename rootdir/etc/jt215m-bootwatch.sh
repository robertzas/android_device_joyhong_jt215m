#!/system/bin/sh
# Dev builds only (scripts/build.sh). No UART on the frame and USB adb may not come up, so
# 300 s after post-fs-data save the logs to /metadata (shared with stock, survives) and, if the
# boot has not completed, reboot: the SoC resets to stock, which keeps ramoops.
D=/metadata/jt215m-debug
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
