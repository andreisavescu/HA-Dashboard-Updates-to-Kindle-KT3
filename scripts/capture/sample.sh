#!/bin/sh
# Read-only 5-second sampler for /mnt/us/capture/SAMPLING -> state.log

OUT_DIR="/mnt/us/capture"
FLAG="$OUT_DIR/SAMPLING"
LOG="$OUT_DIR/state.log"

while [ -f "$FLAG" ]; do
    {
        echo "=== $(date +%s) uptime=$(cut -d' ' -f1 /proc/uptime) ==="
        echo "cmState=$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)"
        echo "scanState=$(lipc-get-prop com.lab126.wifid scanState 2>/dev/null)"
        echo "enable=$(lipc-get-prop com.lab126.wifid enable 2>/dev/null)"
        /usr/bin/wpa_cli -i wlan0 status 2>/dev/null
        ifconfig wlan0 2>/dev/null
        echo "pidfile=$(cat /var/run/udhcpc.wlan0.pid 2>/dev/null)"
        for p in /proc/[0-9]*/cmdline; do
            cmd=$(tr '\0' ' ' < "$p" 2>/dev/null)
            case "$cmd" in
                *udhcpc*|*dhclient*)
                    pid=${p%/cmdline}
                    pid=${pid#/proc/}
                    ppid=$(awk '{print $4}' "/proc/$pid/stat" 2>/dev/null)
                    start=$(awk '{print $22}' "/proc/$pid/stat" 2>/dev/null)
                    echo "proc pid=$pid ppid=$ppid start=$start cmd=$cmd"
                    ;;
            esac
        done
    } >> "$LOG" 2>&1
    sleep 5
done
