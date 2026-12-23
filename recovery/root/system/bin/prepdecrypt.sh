#!/system/bin/sh
#
# Dynamic-partition-aware prepdecrypt for Motorola Edge 50 Fusion (cuscoi)
# Reads Android 16 OS version and security patch levels from logical vendor/system
# partitions (erofs/ext4), mounts persist & modem firmware ro for QSEECom/KeyMint,
# and sets crypto.ready=1.
#

LOGFILE=/tmp/recovery.log
log_info() {
    echo "I:prepdecrypt::$1" >> "$LOGFILE"
}

if command -v resetprop >/dev/null 2>&1; then
    SETPROP=resetprop
elif [ -x /system/bin/resetprop ]; then
    SETPROP=/system/bin/resetprop
else
    SETPROP=setprop
fi

# Fallback values from stock cuscoi W1UUIS36H.110-42-6 prop.default
FALLBACK_OSVER="16"
FALLBACK_PATCH="2026-11-01"

SLOT=$(getprop ro.boot.slot_suffix)
if [ -z "$SLOT" ]; then
    _s=$(getprop ro.boot.slot)
    [ -n "$_s" ] && SLOT="_$_s"
fi
log_info "Starting prepdecrypt (slot=$SLOT, setprop=$SETPROP)"

# Best-effort read-only mounts for QSEECom GPFS listener & firmware loading
mkdir -p /mnt/vendor/persist /vendor/firmware_mnt
if [ -e /dev/block/bootdevice/by-name/persist ]; then
    mount -o ro,noatime /dev/block/bootdevice/by-name/persist /mnt/vendor/persist 2>/dev/null && \
        log_info "Mounted /mnt/vendor/persist (ro)" || log_info "persist mount skipped/already mounted"
fi
if [ -e "/dev/block/bootdevice/by-name/modem$SLOT" ]; then
    mount -o ro,nosuid,nodev "/dev/block/bootdevice/by-name/modem$SLOT" /vendor/firmware_mnt 2>/dev/null && \
        log_info "Mounted /vendor/firmware_mnt (ro)" || log_info "modem mount skipped/already mounted"
fi

# Read build props from logical partitions (fallback to /dev/block/mapper/* or already-mounted /vendor,/system)
TEMPVEN=/tmp_ven_pd
TEMPSYS=/tmp_sys_pd
ven_mounted=0
sys_mounted=0

ven_patch=""
os_ver=""
os_patch=""

# Try reading from already-mounted vendor first, else mount logical mapper device
if [ -f /vendor/build.prop ]; then
    VENPROP=/vendor/build.prop
else
    VENDEV="/dev/block/mapper/vendor$SLOT"
    if [ ! -e "$VENDEV" ]; then
        VENDEV="/dev/block/mapper/vendor"
    fi
    if [ -e "$VENDEV" ]; then
        mkdir -p "$TEMPVEN"
        if mount -t erofs -o ro "$VENDEV" "$TEMPVEN" 2>/dev/null || mount -o ro "$VENDEV" "$TEMPVEN" 2>/dev/null; then
            ven_mounted=1
            [ -f "$TEMPVEN/build.prop" ] && VENPROP="$TEMPVEN/build.prop"
            log_info "Mounted $VENDEV for vendor props"
        fi
    fi
fi

if [ -n "$VENPROP" ] && [ -f "$VENPROP" ]; then
    ven_patch=$(grep -m1 '^ro.vendor.build.security_patch=' "$VENPROP" | cut -d= -f2- | tr -d '\r')
    log_info "Read vendor security patch: ${ven_patch:-<empty>}"
fi

if [ -f /system/system/build.prop ]; then
    SYSPROP=/system/system/build.prop
elif [ -f /system_root/system/build.prop ]; then
    SYSPROP=/system_root/system/build.prop
else
    SYSDEV="/dev/block/mapper/system$SLOT"
    if [ ! -e "$SYSDEV" ]; then
        SYSDEV="/dev/block/mapper/system"
    fi
    if [ -e "$SYSDEV" ]; then
        mkdir -p "$TEMPSYS"
        if mount -t erofs -o ro "$SYSDEV" "$TEMPSYS" 2>/dev/null || mount -o ro "$SYSDEV" "$TEMPSYS" 2>/dev/null; then
            sys_mounted=1
            if [ -f "$TEMPSYS/system/build.prop" ]; then
                SYSPROP="$TEMPSYS/system/build.prop"
            elif [ -f "$TEMPSYS/build.prop" ]; then
                SYSPROP="$TEMPSYS/build.prop"
            fi
            log_info "Mounted $SYSDEV for system props"
        fi
    fi
fi

if [ -n "$SYSPROP" ] && [ -f "$SYSPROP" ]; then
    os_ver=$(grep -m1 '^ro.build.version.release=' "$SYSPROP" | cut -d= -f2- | tr -d '\r')
    os_patch=$(grep -m1 '^ro.build.version.security_patch=' "$SYSPROP" | cut -d= -f2- | tr -d '\r')
    log_info "Read system os_ver=${os_ver:-<empty>} os_patch=${os_patch:-<empty>}"
fi

[ -z "$os_ver" ] && os_ver="$FALLBACK_OSVER"
[ -z "$os_patch" ] && os_patch="${ven_patch:-$FALLBACK_PATCH}"
[ -z "$ven_patch" ] && ven_patch="${os_patch:-$FALLBACK_PATCH}"

$SETPROP ro.build.version.release "$os_ver"
$SETPROP ro.build.version.security_patch "$os_patch"
$SETPROP ro.vendor.build.security_patch "$ven_patch"
$SETPROP ro.bootimage.build.security_patch "$ven_patch"

if [ -f /prop.default ]; then
    sed -i "s/^ro.build.version.release=.*/ro.build.version.release=$os_ver/" /prop.default 2>/dev/null || true
    sed -i "s/^ro.build.version.security_patch=.*/ro.build.version.security_patch=$os_patch/" /prop.default 2>/dev/null || true
    sed -i "s/^ro.vendor.build.security_patch=.*/ro.vendor.build.security_patch=$ven_patch/" /prop.default 2>/dev/null || true
fi

if [ "$ven_mounted" = "1" ]; then
    umount "$TEMPVEN" 2>/dev/null || true
    rmdir "$TEMPVEN" 2>/dev/null || true
fi
if [ "$sys_mounted" = "1" ]; then
    umount "$TEMPSYS" 2>/dev/null || true
    rmdir "$TEMPSYS" 2>/dev/null || true
fi

setprop crypto.ready 1
log_info "Finished prepdecrypt: release=$os_ver os_patch=$os_patch ven_patch=$ven_patch crypto.ready=$(getprop crypto.ready)"
exit 0
