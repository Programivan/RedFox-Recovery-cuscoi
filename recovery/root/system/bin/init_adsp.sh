#!/system/bin/sh
#
# Mount modem<slot> read-only at /vendor/firmware_mnt and boot ADSP so Qualcomm
# PMIC Glink (qti_battery_charger) registers real battery capacity/status/voltage.
#

LOGFILE="/tmp/recovery.log"
log_print() {
    echo "I:init_adsp::$1" >> "$LOGFILE"
}

SLOT=$(getprop ro.boot.slot_suffix)
if [ -z "$SLOT" ]; then
    SUF=$(getprop ro.boot.slot)
    [ -n "$SUF" ] && SLOT="_$SUF"
fi

# Wait briefly for bootdevice symlink
i=0
while [ $i -lt 10 ]; do
    [ -e "/dev/block/bootdevice/by-name/modem${SLOT}" ] && break
    sleep 1
    i=$((i + 1))
done

mkdir -p /vendor/firmware_mnt
if ! ls -A /vendor/firmware_mnt 2>/dev/null | grep -q .; then
    for dev in "/dev/block/bootdevice/by-name/modem${SLOT}" "/dev/block/by-name/modem${SLOT}"; do
        if [ -e "$dev" ]; then
            mount -t ext4 -o ro,context=u:object_r:firmware_file:s0 "$dev" /vendor/firmware_mnt 2>/dev/null || \
                mount -o ro "$dev" /vendor/firmware_mnt 2>/dev/null
            if ls -A /vendor/firmware_mnt 2>/dev/null | grep -q .; then
                log_print "Mounted modem${SLOT} ro from $dev"
                break
            fi
        fi
    done
fi

if ls /vendor/firmware_mnt/image/adsp* >/dev/null 2>&1 && [ -e /sys/kernel/boot_adsp/boot ]; then
    STATE=$(cat /sys/class/remoteproc/remoteproc0/state 2>/dev/null)
    if [ "$STATE" != "running" ]; then
        echo 1 > /sys/kernel/boot_adsp/boot 2>/dev/null
        log_print "Triggered /sys/kernel/boot_adsp/boot (previous state=$STATE)"
    else
        log_print "ADSP already running"
    fi
else
    log_print "Skipping ADSP boot (firmware or /sys/kernel/boot_adsp/boot missing)"
fi

exit 0
