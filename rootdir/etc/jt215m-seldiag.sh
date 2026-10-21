#!/system/bin/sh
# Dev builds only (SPEC P9.6): every property set fails its SELinux check ("denied ...
# permissive=0") although the kernel is permissive. Record what libselinux sees: selinuxfs
# state and the kernel access query libselinux makes for ueventd's ro.cold_boot_done.
D=/metadata/jt215m-debug
mkdir -p $D
exec > $D/seldiag.txt 2>&1
set -x
grep -E 'selinux|proc|sysfs' /proc/mounts
grep selinux /proc/filesystems
cat /sys/fs/selinux/enforce; echo
cat /sys/fs/selinux/deny_unknown; echo
cat /sys/fs/selinux/policyvers; echo
ls -la /sys/fs/selinux/
od -An -tx4 -N20 /sys/fs/selinux/status
idx=$(cat /sys/fs/selinux/class/property_service/index)
bit=$(cat /sys/fs/selinux/class/property_service/perms/set)
echo "property_service index $idx, set bit $bit"
exec 3<>/sys/fs/selinux/access
printf 'u:r:ueventd:s0 u:object_r:cold_boot_done_prop:s0 %d %x' "$idx" $((1 << (bit - 1))) >&3
echo "write rc $?"
read -r -u3 answer
echo "answer: $answer"
exec 3<&-
setprop debug.jt215m.seldiag 1
getprop debug.jt215m.seldiag
getprop ro.cold_boot_done
sync
sleep 40
dmesg > $D/seldiag-dmesg.txt
getprop > $D/seldiag-getprop.txt
sync
