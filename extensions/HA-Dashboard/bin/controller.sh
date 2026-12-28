#!/bin/sh

# Configuration
URL="http://192.168.1.124:5000"
INTERVAL=120
DOWNLOAD_TIMEOUT=45
WGET_TIMEOUT=10
MIN_SIZE=1000
MAX_SIZE=2097152
WIDTH=600
HEIGHT=800

DIR="/mnt/us/linkss/screensavers"
SS00="$DIR/bg_ss00.png"
SS01="$DIR/bg_ss01.png"

TMP="/mnt/us/ha-dashboard.png"
STAGE00="$DIR/.bg_ss00.ha-dashboard-new"
STAGE01="$DIR/.bg_ss01.ha-dashboard-new"

BACKUP00="/mnt/us/ha-dashboard-original-bg_ss00.png"
BACKUP01="/mnt/us/ha-dashboard-original-bg_ss01.png"

LOG="/mnt/us/ha-dashboard.log"
LOCK="/mnt/us/ha-dashboard.lock"
STOP_FLAG="/mnt/us/ha-dashboard.stop"
RTC_WAKEUP="/sys/class/rtc/rtc0/device/power/wakeup"

RTC_ORIGINAL=""
RTC_CHANGED=0

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> "$LOG"
}

restore_rtc() {
    if [ "$RTC_CHANGED" -eq 1 ]; then
        echo "$RTC_ORIGINAL" > "$RTC_WAKEUP" 2>/dev/null
        RTC_CHANGED=0
        log "RTC wakeup restored to $RTC_ORIGINAL"
    fi
}

cleanup() {
    restore_rtc
    rm -f "$STAGE00" "$STAGE01"
    rmdir "$LOCK" 2>/dev/null
}

trap cleanup EXIT
trap 'exit 1' HUP INT TERM

check_network() {
    CM_STATE=$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)
    WPA_STATE=$(/usr/bin/wpa_cli -i wlan0 status 2>/dev/null |
        sed -n 's/^wpa_state=//p')

    [ "$CM_STATE" = "CONNECTED" ] || return 1
    [ "$WPA_STATE" = "COMPLETED" ] || return 1
    ifconfig wlan0 2>/dev/null | grep -q 'inet addr:' || return 1
    route -n 2>/dev/null | grep -q '^0\.0\.0\.0' || return 1

    return 0
}

make_backups() {
    [ -s "$SS00" ] && [ -s "$SS01" ] || {
        log "ERROR: one or both original screensaver images are missing"
        return 1
    }

    if [ ! -s "$BACKUP00" ]; then
        cp -p "$SS00" "$BACKUP00" || return 1
        log "Backed up original bg_ss00.png"
    fi

    if [ ! -s "$BACKUP01" ]; then
        cp -p "$SS01" "$BACKUP01" || return 1
        log "Backed up original bg_ss01.png"
    fi

    return 0
}

validate_image() {
    [ -s "$TMP" ] || {
        log "ERROR: downloaded image is empty"
        return 1
    }

    SIZE=$(wc -c < "$TMP")

    if [ "$SIZE" -lt "$MIN_SIZE" ] || [ "$SIZE" -gt "$MAX_SIZE" ]; then
        log "ERROR: image size outside allowed range: $SIZE"
        return 1
    fi

    SIG=$(od -An -tx1 -N8 "$TMP" | tr -d ' \n')
    [ "$SIG" = "89504e470d0a1a0a" ] || {
        log "ERROR: invalid PNG signature"
        return 1
    }

    IHDR_LEN=$(od -An -tx1 -j8 -N4 "$TMP" | tr -d ' \n')
    IHDR_TYPE=$(od -An -tx1 -j12 -N4 "$TMP" | tr -d ' \n')

    [ "$IHDR_LEN" = "0000000d" ] && [ "$IHDR_TYPE" = "49484452" ] || {
        log "ERROR: invalid PNG IHDR"
        return 1
    }

    set -- $(od -An -tx1 -j16 -N8 "$TMP")
    [ "$#" -eq 8 ] || {
        log "ERROR: cannot read PNG dimensions"
        return 1
    }

    IMG_WIDTH=$((0x$1$2$3$4))
    IMG_HEIGHT=$((0x$5$6$7$8))

    [ "$IMG_WIDTH" -eq "$WIDTH" ] && [ "$IMG_HEIGHT" -eq "$HEIGHT" ] || {
        log "ERROR: unexpected dimensions ${IMG_WIDTH}x${IMG_HEIGHT}"
        return 1
    }

    END_OFFSET=$((SIZE - 8))
    IEND=$(od -An -tx1 -j"$END_OFFSET" -N4 "$TMP" | tr -d ' \n')

    [ "$IEND" = "49454e44" ] || {
        log "ERROR: PNG is truncated or missing IEND"
        return 1
    }

    log "PNG validated: ${IMG_WIDTH}x${IMG_HEIGHT}, ${SIZE} bytes"
    return 0
}

update_screensavers() {
    rm -f "$STAGE00" "$STAGE01"

    # Stage both complete images before replacing either destination.
    cp "$TMP" "$STAGE00" || {
        log "ERROR: could not stage bg_ss00.png"
        return 1
    }

    cp "$TMP" "$STAGE01" || {
        log "ERROR: could not stage bg_ss01.png"
        rm -f "$STAGE00" "$STAGE01"
        return 1
    }

    chmod 777 "$STAGE00" "$STAGE01" || return 1
    sync

    # Each rename is atomic because staging and destinations share a filesystem.
    if ! mv -f "$STAGE00" "$SS00"; then
        log "ERROR: could not replace bg_ss00.png"
        rm -f "$STAGE00" "$STAGE01"
        return 1
    fi

    if ! mv -f "$STAGE01" "$SS01"; then
        log "ERROR: could not replace bg_ss01.png; restoring first slot"

        cp "$BACKUP00" "$STAGE00" &&
            mv -f "$STAGE00" "$SS00"

        rm -f "$STAGE01" "$STAGE00"
        sync
        return 1
    fi

    sync
    log "Both native screensaver images updated successfully"
    return 0
}

download_image() {
    log "Waiting for native Wi-Fi recovery"

    CONNECTED=0
    ELAPSED=0

    while [ "$ELAPSED" -lt 30 ]; do
        if check_network; then
            CONNECTED=1
            break
        fi
        sleep 2
        ELAPSED=$((ELAPSED + 2))
    done

    if [ "$CONNECTED" -ne 1 ]; then
        log "ERROR: Wi-Fi did not become ready; skipping refresh"
        return 1
    fi

    log "Wi-Fi ready; downloading weather PNG"

    rm -f "$TMP"

    if ! timeout "$DOWNLOAD_TIMEOUT" wget -q -T "$WGET_TIMEOUT" \
        -O "$TMP" "$URL"; then
        log "ERROR: download failed or timed out"
        rm -f "$TMP"
        return 1
    fi

    if ! validate_image; then
        rm -f "$TMP"
        return 1
    fi
    if ! update_screensavers; then
        log "ERROR: screensaver update failed"
        return 1
    fi

    log "Weather refresh completed"
    return 0
}

# Prevent multiple controller instances.
if ! mkdir "$LOCK" 2>/dev/null; then
    echo "Controller lock exists; refusing to start."
    exit 1
fi

log "RTC weather controller started"

if ! make_backups; then
    log "ERROR: original image backup failed; stopping"
    exit 1
fi

while true; do
    CYCLE_START=$(date +%s)
    log "Starting refresh cycle"

    download_image
    if [ "$1" = "--once" ]; then
        log "One-shot mode completed; not entering RTC suspend"
        exit 0
    fi

    ELAPSED=$(( $(date +%s) - CYCLE_START ))
    SLEEP_SECONDS=$((INTERVAL - ELAPSED))

    if [ "$SLEEP_SECONDS" -lt 1 ]; then
        SLEEP_SECONDS=1
    fi

    RTC_ORIGINAL=$(cat "$RTC_WAKEUP" 2>/dev/null)

    if [ -z "$RTC_ORIGINAL" ]; then
        log "ERROR: cannot read RTC0 wakeup setting"
        sleep 30
        continue
    fi

    if [ "$RTC_ORIGINAL" != "enabled" ]; then
        if ! echo enabled > "$RTC_WAKEUP"; then
            log "ERROR: cannot enable RTC0 wakeup"
            sleep 30
            continue
        fi
        RTC_CHANGED=1
    fi

    log "Suspending for ${SLEEP_SECONDS} seconds"

    WAKE_DEADLINE=$(( $(date +%s) + SLEEP_SECONDS ))

    rtcwake -d /dev/rtc0 -m mem -s "$SLEEP_SECONDS"
    RTC_RC=$?

    restore_rtc

    if [ -f "$STOP_FLAG" ]; then
        log "Stop requested; exiting after wake"
        rm -f "$STOP_FLAG"
        exit 0
    fi

    if [ "$RTC_RC" -eq 0 ] && \
       [ "$(date +%s)" -lt "$((WAKE_DEADLINE - 5))" ]; then
        log "Early/manual wake detected; stopping controller"
        exit 0
    fi

    if [ "$RTC_RC" -ne 0 ]; then
        log "ERROR: rtcwake failed with exit code $RTC_RC"
        sleep 30
    else
        log "RTC wake completed"
    fi
done
