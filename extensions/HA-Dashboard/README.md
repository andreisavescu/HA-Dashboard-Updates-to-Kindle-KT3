# KUAL extension: HA-Dashboard

The supplied Kindle archive confirms this launch chain:

1. `config.xml` registers `menu.json`.
2. `menu.json` maps **Start HA Dashboard** to `./bin/launcher.sh`.
3. `bin/launcher.sh` copies `/mnt/us/rtc-weather-prototype.sh` to `/mnt/us/rtc-weather-2min.sh`, forces `INTERVAL=900`, waits 10 seconds, and starts the runtime copy.
4. The prototype uses a 15-minute interval and displays a low-battery warning when the reported battery level is at or below 20%.

The runtime filename `rtc-weather-2min.sh` and old “2-min” log wording are historical/misleading names. The configured interval is 900 seconds (15 minutes).

`bin/controller.sh` was also present in the supplied extension folder, but the KUAL menu and launcher do not call it. Its role is not confirmed; do not treat it as the active controller.

Do not modify the separate `usbnet`, `linkss`, `MRInstaller`, or `dashsync` extensions.
