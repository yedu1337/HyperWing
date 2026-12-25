#!/system/bin/sh
# HyperWing early boot hook: prepare state directory and clear stale runtime locks.
# Never writes sysfs here; runtime profile applies happen from service/watcher.

MODDIR=${0%/*}
STATE=/data/adb/hyperwing
mkdir -p "$STATE" 2>/dev/null
chmod 700 "$STATE" 2>/dev/null || true
rm -rf "$STATE/lock" "$STATE/stop" "$STATE/watcher.pid" 2>/dev/null
exit 0
