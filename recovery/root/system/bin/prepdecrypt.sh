#!/system/bin/sh
#
# Prepare OS version, security patch level, persist/firmware mounts, and
# decryption readiness for Motorola Edge 50 Fusion (cuscoi) on fox_16.0.
#

SCRIPTNAME="prepdecrypt"
LOGFILE="/tmp/recovery.log"
DEFAULTPROP="/prop.default"

FALLBACK_OSVER="17"
FALLBACK_PATCH="2026-11-01"
FALLBACK_VENPATCH="2026-11-01"

log_print() {
    echo "$1:$SCRIPTNAME::$2" >> "$LOGFILE"
}

log_print "I" "Starting $SCRIPTNAME for cuscoi (fox_14.1)..."

# Guard fastboot / fastbootd modes so decryption services are not started there
BOOTMODE=$(getprop ro.boot.mode)
IS_FASTBOOT=$(getprop ro.boot.fastboot)
CMDLINE=$(cat /proc/cmdline 2>/dev/null)
if [ -n "$IS_FASTBOOT" ] || [ "$BOOTMODE" = "fastboot" ]; then
    log_print "I" "Fastboot mode detected (mode=$BOOTMODE, fastboot=$IS_FASTBOOT); skipping decrypt setup."
    exit 0
fi
case "$CMDLINE" in
    *twrpfastboot*|*skip_initramfs*)
        log_print "I" "Fastboot boot flag in cmdline; skipping decrypt setup."
        exit 0
        ;;
esac

# Choose resetprop if available so ro.* props can be updated cleanly
if [ -x /system/bin/resetprop ]; then
    SETPROP_BIN="/system/bin/resetprop"
elif [ -x /sbin/resetprop ]; then
    SETPROP_BIN="/sbin/resetprop"
else
    SETPROP_BIN="setprop"
fi
log_print "I" "Using property tool: $SETPROP_BIN"

update_prop() {
    key="$1"
    val="$2"
    [ -z "$val" ] && return
    "$SETPROP_BIN" "$key" "$val"
    if [ -f "$DEFAULTPROP" ]; then
        if grep -q "^${key}=" "$DEFAULTPROP"; then
            sed -i "s|^${key}=.*|${key}=${val}|g" "$DEFAULTPROP"
        else
            echo "${key}=${val}" >> "$DEFAULTPROP"
        fi
    fi
    log_print "I" "Set $key=$val (active=$(getprop "$key"))"
}

SLOT=$(getprop ro.boot.slot_suffix)
if [ -z "$SLOT" ]; then
    SUF=$(getprop ro.boot.slot)
    [ -n "$SUF" ] && SLOT="_$SUF"
fi
log_print "I" "Active slot suffix: $SLOT"
log_print "I" "ro.crypto.state=$(getprop ro.crypto.state) ro.crypto.type=$(getprop ro.crypto.type)"

# Mount persist & modem read-only for TZ listeners and firmware loading
mkdir -p /mnt/vendor/persist /vendor/firmware_mnt
if ! ls -A /mnt/vendor/persist 2>/dev/null | grep -q .; then
    for dev in "/dev/block/bootdevice/by-name/persist" "/dev/block/by-name/persist"; do
        if [ -b "$dev" ] || [ -L "$dev" ]; then
            mount -t ext4 -o ro "$dev" /mnt/vendor/persist 2>/dev/null || \
                mount -o ro "$dev" /mnt/vendor/persist 2>/dev/null
            if ls -A /mnt/vendor/persist 2>/dev/null | grep -q .; then
                log_print "I" "Mounted persist ro from $dev"
                break
            fi
        fi
    done
fi

if ! ls -A /vendor/firmware_mnt 2>/dev/null | grep -q .; then
    for dev in "/dev/block/bootdevice/by-name/modem${SLOT}" "/dev/block/by-name/modem${SLOT}"; do
        if [ -b "$dev" ] || [ -L "$dev" ]; then
            mount -t ext4 -o ro,context=u:object_r:firmware_file:s0 "$dev" /vendor/firmware_mnt 2>/dev/null || \
                mount -o ro "$dev" /vendor/firmware_mnt 2>/dev/null
            if ls -A /vendor/firmware_mnt 2>/dev/null | grep -q .; then
                log_print "I" "Mounted modem$SLOT ro from $dev"
                break
            fi
        fi
    done
fi

# Helper to mount a logical partition read-only without assuming filesystem type
mount_ro_auto() {
    src="$1"
    dst="$2"
    mkdir -p "$dst"
    mount -o ro "$src" "$dst" 2>/dev/null && return 0
    mount -t erofs -o ro "$src" "$dst" 2>/dev/null && return 0
    mount -t ext4 -o ro "$src" "$dst" 2>/dev/null && return 0
    return 1
}

read_prop_file() {
    file="$1"
    key="$2"
    [ -f "$file" ] || return 1
    grep -m 1 "^${key}=" "$file" | cut -d'=' -f2- | tr -d '\r'
}

TEMPVEN="/tmp/v_prop"
TEMPSYS="/tmp/s_prop"
VENPATCH=""
OSVER=""
PATCHLEVEL=""

for vdev in "/dev/block/mapper/vendor${SLOT}" "/dev/block/mapper/vendor" "/dev/block/bootdevice/by-name/vendor${SLOT}"; do
    if [ -e "$vdev" ]; then
        if mount_ro_auto "$vdev" "$TEMPVEN"; then
            VENPATCH=$(read_prop_file "$TEMPVEN/build.prop" "ro.vendor.build.security_patch")
            log_print "I" "Read vendor from $vdev (vendor_patch=$VENPATCH)"
            umount "$TEMPVEN" 2>/dev/null
            rmdir "$TEMPVEN" 2>/dev/null
            break
        fi
    fi
done

for sdev in "/dev/block/mapper/system${SLOT}" "/dev/block/mapper/system" "/dev/block/bootdevice/by-name/system${SLOT}"; do
    if [ -e "$sdev" ]; then
        if mount_ro_auto "$sdev" "$TEMPSYS"; then
            for bp in "$TEMPSYS/system/build.prop" "$TEMPSYS/build.prop"; do
                if [ -f "$bp" ]; then
                    OSVER=$(read_prop_file "$bp" "ro.build.version.release")
                    PATCHLEVEL=$(read_prop_file "$bp" "ro.build.version.security_patch")
                    log_print "I" "Read system from $sdev ($bp): release=$OSVER patch=$PATCHLEVEL"
                    break
                fi
            done
            umount "$TEMPSYS" 2>/dev/null
            rmdir "$TEMPSYS" 2>/dev/null
            break
        fi
    fi
done

# Apply fallbacks matching live cuscoi build when a partition couldn't be read
[ -z "$VENPATCH" ] && VENPATCH="$FALLBACK_VENPATCH" && log_print "I" "Using fallback vendor patch: $VENPATCH"
[ -z "$OSVER" ] && OSVER="$FALLBACK_OSVER" && log_print "I" "Using fallback OS release: $OSVER"
[ -z "$PATCHLEVEL" ] && PATCHLEVEL="$FALLBACK_PATCH" && log_print "I" "Using fallback security patch: $PATCHLEVEL"

update_prop "ro.vendor.build.security_patch" "$VENPATCH"
update_prop "ro.build.version.release" "$OSVER"
update_prop "ro.build.version.security_patch" "$PATCHLEVEL"
update_prop "ro.board.api_level" "202604"

# Record quick diagnostics for KeyMint/QSEECom troubleshooting
for node in /dev/qseecom /dev/smcinvoke /dev/dma_heap/qcom,qseecom /system/lib64/android.hardware.security.rkp-V3-ndk.so /vendor/lib64/libseclog.so; do
    if [ -e "$node" ]; then
        log_print "I" "Present: $node"
    else
        log_print "I" "Absent: $node"
    fi
done

setprop crypto.ready 1
log_print "I" "prepdecrypt complete: crypto.ready=$(getprop crypto.ready)"
exit 0
