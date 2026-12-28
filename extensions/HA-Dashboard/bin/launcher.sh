#!/bin/sh

SCRIPT="/mnt/us/rtc-weather-prototype.sh"
RUN_SCRIPT="/mnt/us/rtc-weather-2min.sh"
LOG="/mnt/us/rtc-weather-prototype.log"

stop_existing() {
    PID=$(pgrep -f '[r]tc-weather-(prototype|2min)\.sh' | head -n 1)
    if [ -n "$PID" ]; then
        kill "$PID" 2>/dev/null
        sleep 1
    fi
}

case "$1" in
    start)
        stop_existing
        cp -f "$SCRIPT" "$RUN_SCRIPT"
        sed -i 's/^INTERVAL=[0-9]*$/INTERVAL=900/' "$RUN_SCRIPT"
        chmod 755 "$RUN_SCRIPT"
        echo "$(date '+%Y-%m-%d %H:%M:%S') KUAL: waiting 10s before starting 15-min dashboard updates" >> "$LOG"
        (
            sleep 10
            echo "$(date '+%Y-%m-%d %H:%M:%S') KUAL: starting 15-min dashboard updates" >> "$LOG"
            nohup /bin/sh "$RUN_SCRIPT" >/dev/null 2>&1 &
        ) &
        ;;
    stop)
        stop_existing
        echo "$(date '+%Y-%m-%d %H:%M:%S') KUAL: stopped weather updates" >> "$LOG"
        ;;
    *)
        exit 1
        ;;
esac
