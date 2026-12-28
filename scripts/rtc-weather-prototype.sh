#!/bin/sh

URL="http://192.168.1.124:5000"
INTERVAL=900
DOWNLOAD_TIMEOUT=45
WGET_TIMEOUT=10
MIN_SIZE=1000
MAX_SIZE=2097152
WIDTH=600
HEIGHT=800

TMP="/mnt/us/rtc-weather-prototype.png"
LOG="/mnt/us/rtc-weather-prototype.log"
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

trap restore_rtc EXIT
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

    log "Wi-Fi ready; downloading image"

    rm -f "$TMP"

    if ! timeout "$DOWNLOAD_TIMEOUT" wget -q -T "$WGET_TIMEOUT" \
        -O "$TMP" "$URL"; then
        log "ERROR: download failed or timed out"
        rm -f "$TMP"
        return 1
    fi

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

    if ! /usr/sbin/eips -g "$TMP" >> "$LOG" 2>&1; then
        log "ERROR: eips display failed"
        return 1
    fi

    BAT=$(gasgauge-info -s 2>/dev/null | tr -dc '0-9')
    if [ -n "$BAT" ] && [ "$BAT" -le 20 ]; then
        /usr/sbin/eips 1 32 "LOW BATTERY: ${BAT}" >> "$LOG" 2>&1
        log "Low battery warning displayed: ${BAT}%"
    fi

    log "Image displayed successfully"
    return 0
}

log "RTC weather prototype started"

while true; do
    CYCLE_START=$(date +%s)
    log "Starting refresh cycle"

    download_image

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
    if [ "$RTC_RC" -eq 0 ] && [ "$(date +%s)" -lt "$((WAKE_DEADLINE - 5))" ]; then
        log "Early/manual wake detected; stopping prototype"
        exit 0
    fi

    if [ "$RTC_RC" -ne 0 ]; then
        log "ERROR: rtcwake failed with exit code $RTC_RC"
        sleep 30
    else
        log "RTC wake completed"
    fi
done
