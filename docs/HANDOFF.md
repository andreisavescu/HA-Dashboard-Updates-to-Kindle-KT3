# Kindle Wi-Fi Wake/Resume & Dashboard Handoff

**Updated:** 2026-12-28. This document consolidates the earlier memory handoff and the later session details supplied for this repository. Where the final on-device fix is unknown, that uncertainty is explicit.

## Device and environment

- Hardware: Kindle Basic 8th generation (KT3), i.MX6SL, ARMv7.
- Firmware: 5.16.2.1.1; Linux 3.10.53-lab126.
- Jailbreak/tooling: WinterBreak, KUAL, MRPI, USBNetLite (`usbnet`), `linkss` Screensavers hack 0.25.N.
- Development Home Assistant endpoint: `http://192.168.1.124:5000`.
- Dashboard PNG: 600×800.
- Kindle SSH address used during testing: `192.168.1.30`.

## Architecture A — Dash Sync and merged native `powerd` controller

The earlier investigation included `/mnt/us/extensions/dashsync/`, with `update.sh`, `config.sh`, and `scheduler.sh`. One observed Wi-Fi state after automatic RTC wake had `wpa_state=COMPLETED` and an IP address while `com.lab126.wifid` `cmState` remained `PENDING`; manual power-button wake reached `CONNECTED`.

Separately, the morning weather work centered on `/mnt/us/rtc-weather-controller.merged.sh`. This controller uses the Kindle's native LIPC/powerd event loop, not the direct `rtcwake` loop:

- `lipc-wait-event` listens for events from `com.lab126.powerd`.
- It detects the native screensaver transition.
- On `readyToSuspend`, it requests a wake with `lipc-set-prop -i com.lab126.powerd rtcWakeup "$INTERVAL"`.
- It updates the two native screensaver images and handles wake/Wi-Fi recovery.

The active file was restored from `.merged.sh` and its interval changed from 300 to 120 seconds during the later handoff conversation. Shell syntax validation passed. A captured log showed initial image download success, native screensaver transition, 120-second wake scheduling, and a wake. One cycle did not recover Wi-Fi within the controller's 30-second wait and skipped that refresh.

A later lock/startup issue was reported. The user then fixed the problem with Gemini in approximately ten minutes. The exact final change and final state of this branch have not been supplied; do not claim the intermediate state is the final working version.

## Architecture B — direct RTC prototype and KUAL HA-Dashboard

This is a distinct implementation path from Architecture A.

The prototype used the RTC0 device directly, with the tested suspend command:

```sh
rtcwake -d /dev/rtc0 -m mem -s 60
```

Two consecutive 60-second suspend/resume tests succeeded in approximately 62 seconds each. The test restored the original RTC0 wakeup setting (`disabled`). This demonstrated RTC0 wake capability on this device; it did not alone prove Wi-Fi recovery.

The later session notes describe:

- Prototype file: `/mnt/us/rtc-weather-prototype.sh`.
- Configured interval: `INTERVAL=900` (15 minutes).
- Active runtime copy: `/mnt/us/rtc-weather-2min.sh` (filename does not match the recorded 900-second setting; inspect contents rather than relying on its name).
- KUAL extension: `/mnt/us/extensions/HA-Dashboard/`.
- Launcher behavior described in the session: copies/starts the runtime script, applies a 10-second exit delay, and preserves `INTERVAL=900`.
- Battery warning threshold: 20%, temporarily 40% during testing.
- Battery percentage is read from `gasgauge-info -s`.
- Low-battery text is displayed using `/usr/sbin/eips` at row 32.

The full prototype and full launcher were not included in the supplied session text. This repository therefore records the known patch and behavior but does not invent a complete runnable controller.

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

The user explicitly required USBNetwork to remain intact. Do not alter:
- `/mnt/us/extensions/usbnet/`
- `/mnt/us/extensions/linkss/`
- `/mnt/us/extensions/MRInstaller/`
- `/mnt/us/extensions/dashsync/`

Dash Sync is separate. Its complete behavior was not established in the handoff; do not infer it from its name.

## Important paths

| Purpose | Path |
|---|---|
| Merged morning controller | `/mnt/us/rtc-weather-controller.merged.sh` |
| Active merged-controller path used during restore | `/mnt/us/rtc-weather-controller.sh` |
| Direct RTC prototype | `/mnt/us/rtc-weather-prototype.sh` |
| Runtime copy named in later session | `/mnt/us/rtc-weather-2min.sh` |
| Controller log | `/mnt/us/rtc-weather-controller.log` |
| KUAL extension | `/mnt/us/extensions/HA-Dashboard/` |
| Screensaver image 1 | `/mnt/us/linkss/screensavers/bg_ss00.png` |
| Screensaver image 2 | `/mnt/us/linkss/screensavers/bg_ss01.png` |
| Dash Sync extension | `/mnt/us/extensions/dashsync/` |
| USBNetwork extension | `/mnt/us/extensions/usbnet/` |

## Guardrails for future work

1. Keep the two architectures separate in docs and code.
2. Do not infer the final Gemini fix; add it only when its exact changes are available.
3. Back up scripts before edits and validate with `/bin/sh -n`.
4. Preserve USBNetwork, linkss, MRInstaller, and Dash Sync.
5. Never delete a lock until confirming no controller process is active.
6. Do not treat an unreachable SSH connection during suspend as proof of a crash.
7. Do not publish a partial patch as a complete runnable script.
