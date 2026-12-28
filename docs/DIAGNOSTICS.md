# Live RTC and Wi-Fi Diagnostics

These notes describe the read-only capture approach used during development. Run captures only when you understand how they affect the timing and power state being measured.

## Clock and uptime

Compare epoch time and kernel uptime while awake:

```sh
date +%s
cat /proc/uptime
```

A prior awake-state check found them advancing consistently, within approximately 0.03 seconds over 10 seconds. For suspend analysis, record both before and after the suspend interval.

## Wi-Fi state snapshot

```sh
echo "=== $(date +%s) uptime=$(cut -d' ' -f1 /proc/uptime) ==="
echo "cmState=$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)"
echo "scanState=$(lipc-get-prop com.lab126.wifid scanState 2>/dev/null)"
echo "enable=$(lipc-get-prop com.lab126.wifid enable 2>/dev/null)"
/usr/bin/wpa_cli -i wlan0 status 2>/dev/null
ifconfig wlan0 2>/dev/null
echo "pidfile=$(cat /var/run/udhcpc.wlan0.pid 2>/dev/null)"
```

Do not treat `wpa_state=COMPLETED` or an assigned IP as equivalent to Kindle `wifid` reporting `CONNECTED`. Both layers were observed to disagree during an automatic wake.

## Five-second sampler

`scripts/capture/sample.sh` writes a snapshot every five seconds while `/mnt/us/capture/SAMPLING` exists. It records:
- epoch time and uptime
- `cmState`, `scanState`, and Wi-Fi enable property
- `wpa_cli` status and interface configuration
- DHCP PID file
- matching `udhcpc`/`dhclient` processes, parent PID, and process start time

Start it:

```sh
mkdir -p /mnt/us/capture
: > /mnt/us/capture/state.log
touch /mnt/us/capture/SAMPLING
sh /mnt/us/capture/sample.sh &
```

Stop it:

```sh
rm -f /mnt/us/capture/SAMPLING
```

## Optional strace capture

The earlier investigation verified that `strace` could attach to `scheduler.sh` and `wifid -f`, using timestamped syscall tracing. Example options used:

```text
-f -ff -ttt -T -e trace=execve,clone,fork,vfork,exit_group,wait4
```

Use only if `strace` is installed and the process can safely be attached on the target firmware. Record the exact command, PID, and output path.

## Capture discipline

For an unattended RTC wake capture, do not press the power button, toggle Wi-Fi, or manually run `ifup` during the capture window. Those actions can change the wake sequence being investigated.

Stop the sampler and trace processes cleanly when finished. Do not leave diagnostic loops running indefinitely.
