# Kindle RTC Wake/Resume & Dashboard Handoff

**Updated:** 2026-12-28. This document consolidates the supplied device and troubleshooting notes. Unverified behavior is identified rather than presented as working.

## Device and environment

- Hardware: Kindle Basic 8th generation (KT3), i.MX6SL, ARMv7.
- Firmware: 5.16.2.1.1; Linux 3.10.53-lab126.
- Jailbreak/tooling: WinterBreak, KUAL, MRPI, USBNetLite (`usbnet`), `linkss` Screensavers hack 0.25.N.
- Development Home Assistant endpoint: `http://192.168.1.124:5000`.
- Dashboard PNG: 600×800.
- Kindle SSH address used during testing: `192.168.1.30`.

## Direct RTC prototype and KUAL HA-Dashboard

This is the sole controller approach documented by this repository.

The prototype uses the RTC0 device directly, with the tested suspend command:

```sh
rtcwake -d /dev/rtc0 -m mem -s 60
```

Two consecutive 60-second suspend/resume tests succeeded in approximately 62 seconds each. The test restored the original RTC0 wakeup setting (`disabled`). This demonstrated RTC0 wake capability on this device; it did not alone prove that the complete dashboard refresh and Wi-Fi recovery workflow was reliable.

The supplied device files confirm:

- Prototype file: `/mnt/us/rtc-weather-prototype.sh`.
- Configured interval in `rtc-weather-prototype.sh`: `INTERVAL=900` (15 minutes).
- Low-battery overlay threshold in the prototype: `BAT <= 20`.
- Active runtime copy: `/mnt/us/rtc-weather-2min.sh` (filename does not match the recorded 900-second setting; inspect contents rather than relying on its name).
- KUAL extension: `/mnt/us/extensions/HA-Dashboard/`.
- `config.xml` loads `menu.json`; the menu's **Start HA Dashboard** action invokes `bin/launcher.sh`.
- `launcher.sh` copies the prototype to `rtc-weather-2min.sh`, applies `INTERVAL=900`, waits 10 seconds, and starts the runtime copy.
- The launcher's original log text said “2-min” despite the 900-second interval; the committed launcher text is corrected to “15-min”.
- `bin/controller.sh` is also present in the supplied extension directory, but is not invoked by the menu/launcher chain. Its separate role remains unconfirmed.
- Battery warning threshold: 20%, temporarily 40% during testing.
- Battery percentage is read from `gasgauge-info -s`.
- Low-battery text is displayed using `/usr/sbin/eips` at row 32.

The supplied archive contained the complete prototype, launcher, KUAL metadata/menu, and a separate `controller.sh`. These are committed as source files. The separate controller is retained for completeness but is not documented as the active launch path.

The earlier native `powerd`/LIPC controller was not demonstrated to be working reliably. It is intentionally not included as an implementation or alternative architecture here.

## Low-battery `eips` details

Known patch:

```sh
BAT=$(gasgauge-info -s 2>/dev/null | tr -dc '0-9')
if [ -n "$BAT" ] && [ "$BAT" -le 20 ]; then
    /usr/sbin/eips 1 32 "LOW BATTERY: ${BAT}" >> "$LOG" 2>&1
    log "Low battery warning displayed: ${BAT}%"
fi
```

Display findings:
- Row 32 rendered cleanly.
- Row 38 was out of range (`y = 936`, outside the 0–800 framebuffer).
- `%` produced `character "%" not available` on this `eips` build, so the displayed stamp omits the percent sign.
- The threshold was temporarily raised to 40 for testing; intended threshold recorded as 20.

## Wi-Fi/RTC diagnostic findings

- While awake, `date +%s` and `/proc/uptime` advanced consistently, within approximately 0.03 seconds over a 10-second sample.
- `strace` attach was tested on `scheduler.sh` and `wifid -f`.
- A read-only sampler captured `cmState`, `scanState`, `enable`, `wpa_cli status`, `ifconfig wlan0`, DHCP PID, and DHCP process ancestry.
- During an earlier automatic wake, supplicant state and IP could look ready while Kindle's `wifid cmState` remained `PENDING`.
- Do not press the power button, toggle Wi-Fi, or run `ifup` during an unattended capture if the purpose is to observe the unmodified wake sequence.

## Preserve unrelated extensions

Do not alter:
- `/mnt/us/extensions/usbnet/`
- `/mnt/us/extensions/linkss/`
- `/mnt/us/extensions/MRInstaller/`
- `/mnt/us/extensions/dashsync/`

Dash Sync is separate from HA-Dashboard; keep its files and behavior independent.

## Important paths

| Purpose | Path |
|---|---|
| Direct RTC prototype | `/mnt/us/rtc-weather-prototype.sh` |
| Runtime copy named in later session | `/mnt/us/rtc-weather-2min.sh` |
| Controller log | `/mnt/us/rtc-weather-controller.log` |
| KUAL extension | `/mnt/us/extensions/HA-Dashboard/` |
| Screensaver image 1 | `/mnt/us/linkss/screensavers/bg_ss00.png` |
| Screensaver image 2 | `/mnt/us/linkss/screensavers/bg_ss01.png` |
| Dash Sync extension | `/mnt/us/extensions/dashsync/` |
| USBNetwork extension | `/mnt/us/extensions/usbnet/` |

## Guardrails for future work

1. Keep this repository focused on the direct RTC prototype.
2. Do not describe the earlier native `powerd`/LIPC controller as working or as a supported alternative.
3. Back up scripts before edits and validate with `/bin/sh -n`.
4. Preserve USBNetwork, linkss, MRInstaller, and Dash Sync.
5. Never delete a lock until confirming no controller process is active.
6. Do not treat an unreachable SSH connection during suspend as proof of a crash.
7. Do not publish a partial patch as a complete runnable script.
