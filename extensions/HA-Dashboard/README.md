# KUAL extension: HA-Dashboard

The device extension was located at:

```text
/mnt/us/extensions/HA-Dashboard/
```

The later session reported a launcher with a 10-second exit delay and a runtime copy of the RTC prototype. It also recorded this patch to force the copied runtime script to a 15-minute interval:

```sh
sed -i 's/^INTERVAL=[0-9]*$/INTERVAL=900/' "$RUN_SCRIPT"
```

This is a **patch reference**, not a complete launcher. The full tested launcher source was not included in the supplied handoff, so this repository intentionally does not invent a runnable `launcher.sh`.

Before adding the real launcher, capture it from the Kindle and verify:
- the exact source and destination paths,
- whether it copies the prototype to `rtc-weather-2min.sh`,
- its 10-second delay,
- how it prevents duplicate instances,
- how it handles stale locks and cleanup,
- that it preserves the intended `INTERVAL=900`.

Do not modify the separate `usbnet`, `linkss`, `MRInstaller`, or `dashsync` extensions.
