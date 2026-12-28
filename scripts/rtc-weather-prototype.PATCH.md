# RTC weather prototype — patch reference, not a complete script

The full `/mnt/us/rtc-weather-prototype.sh` was not present in the supplied handoff text. Keep the actual local/device copy as the source of truth; do not replace it with a reconstructed or partial script.

Known configuration from the later session:

```sh
INTERVAL=900
```

Known low-battery patch, inserted inside the image display routine immediately after the successful `eips -g "$TMP"` display operation:

```sh
BAT=$(gasgauge-info -s 2>/dev/null | tr -dc '0-9')
if [ -n "$BAT" ] && [ "$BAT" -le 20 ]; then
    /usr/sbin/eips 1 32 "LOW BATTERY: ${BAT}" >> "$LOG" 2>&1
    log "Low battery warning displayed: ${BAT}%"
fi
```

Recorded observations:
- Intended low-battery threshold: 20%; it was temporarily set to 40 during testing.
- `eips` row 32 rendered cleanly.
- Row 38 was outside the usable 800-pixel framebuffer.
- `%` was not available in the installed `eips` character set; omit it from the visible stamp.

Before using the patch, inspect the real script to confirm the insertion point, variable names, and display command. Validate the edited script:

```sh
/bin/sh -n /mnt/us/rtc-weather-prototype.sh
```

The later runtime file was named `rtc-weather-2min.sh`, but the recorded interval was 900 seconds. Inspect the file contents rather than trusting its filename.
