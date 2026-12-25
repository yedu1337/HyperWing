#!/system/bin/sh
# HyperWing late_start service: start the PUBG foreground watcher after boot.

MODDIR=${0%/*}
STATE=/data/adb/hyperwing
BIN="$MODDIR/bin/hyperwing"
mkdir -p "$STATE" 2>/dev/null
chmod 700 "$STATE" 2>/dev/null || true
[ -f "$BIN" ] || exit 0

i=0
while [ "$(getprop sys.boot_completed 2>/dev/null)" != "1" ] && [ "$i" -lt 90 ]; do
  sleep 1
  i=$((i + 1))
done

sh "$BIN" daemon start >>"$STATE/service.out" 2>&1
exit 0
