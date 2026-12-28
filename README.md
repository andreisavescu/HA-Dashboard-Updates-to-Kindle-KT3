# Kindle Home Assistant Dashboard (KT3)

Scripts, KUAL integration notes, and diagnostics for refreshing a Home Assistant dashboard image on a jailbroken Kindle Basic 8th Generation (KT3).

> **Status:** Device-specific experimental project. The documented environment is a KT3 running firmware 5.16.2.1.1. Compatibility with other models and firmware is unverified.

## Controller architecture

This repository documents one approach:

1. **Direct RTC prototype** — a separate `rtcwake -d /dev/rtc0 -m mem` approach, later paired with a KUAL launcher and a low-battery `eips` overlay. The committed prototype and KUAL launcher both use a 15-minute interval (`INTERVAL=900`). The prototype displays a low-battery warning at or below 20%.

The earlier native `powerd`/LIPC controller was not demonstrated to be working reliably and is intentionally excluded from this project's documented implementation.

The direct RTC suspend/resume mechanism was tested with two consecutive 60-second cycles. That established RTC0 wake capability on this device, but does not by itself establish that every part of the dashboard refresh and Wi-Fi recovery workflow is reliable. The full final prototype and launcher still need to be added before this can be called a ready-to-install release.

## Tested environment

| Component | Configuration |
|---|---|
| Device | Kindle Basic 8th generation (KT3), i.MX6SL |
| Firmware | 5.16.2.1.1 |
| Kernel | Linux 3.10.53-lab126, ARMv7 |
| Jailbreak/tooling | WinterBreak, KUAL, MRPI, USBNetLite |
| Screensaver integration | `linkss` Screensavers hack 0.25.N |
| Dashboard image | PNG, 600×800 |
| Development HA endpoint | `http://192.168.1.124:5000` |

Change the endpoint to your own Home Assistant image URL.

## Repository map

- `docs/HANDOFF.md` — project history and direct RTC prototype notes.
- `docs/DIAGNOSTICS.md` — read-only Wi-Fi, RTC, and capture notes.
- `scripts/capture/sample.sh` — five-second state sampler for an unattended capture.
- `scripts/rtc-weather-prototype.PATCH.md` — exact known patch notes; the full device script is intentionally not fabricated.
- `extensions/HA-Dashboard/config.xml` and `menu.json` — KUAL extension metadata and menu.
- `extensions/HA-Dashboard/bin/launcher.sh` — active KUAL launch path.
- `extensions/HA-Dashboard/bin/controller.sh` — present on the device, but not called by the menu launcher; its role is not confirmed.

## Device paths used during development

```text
/mnt/us/linkss/screensavers/bg_ss00.png
/mnt/us/linkss/screensavers/bg_ss01.png
/mnt/us/rtc-weather-prototype.sh
/mnt/us/rtc-weather-2min.sh
/mnt/us/extensions/HA-Dashboard/bin/launcher.sh
```

The later prototype's active runtime copy was named `rtc-weather-2min.sh`, even though the recorded configured interval was 900 seconds. Do not infer the interval from the filename; inspect the script.

## Low-battery overlay

The later RTC prototype session tested a low-battery warning:

```sh
BAT=$(gasgauge-info -s 2>/dev/null | tr -dc '0-9')
if [ -n "$BAT" ] && [ "$BAT" -le 20 ]; then
    /usr/sbin/eips 1 32 "LOW BATTERY: ${BAT}" >> "$LOG" 2>&1
fi
```

- Threshold: 20% (temporarily raised to 40% during testing).
- Screen row 32 rendered cleanly.
- Row 38 was outside the usable 800-pixel framebuffer.
- The percent character was unavailable in this build of `eips`; the visible stamp omits it.

## Preserve unrelated extensions

Do not modify or remove these while working on this project:

- `usbnet` (USBNetwork)
- `linkss`
- `MRInstaller`
- `dashsync`

Dash Sync is separate from HA-Dashboard. Keep its files and behavior independent.

## Safety

- Back up device scripts before editing.
- Validate shell scripts with `/bin/sh -n script.sh`.
- Never run two controller instances concurrently.
- Inspect processes before removing a lock directory.
- Do not deploy until the exact complete prototype and launcher have been added and tested on the target device.

## License

No license has been selected. Until a license is added, all rights are reserved by default. Do not assume permission to redistribute third-party code incorporated from the original weather repository.
