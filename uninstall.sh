#!/system/bin/sh
# HyperWing uninstall hook: stop watcher, restore snapshot values, remove state.

MODDIR=${0%/*}
BIN="$MODDIR/bin/hyperwing"
STATE=/data/adb/hyperwing

if [ -f "$BIN" ]; then
  sh "$BIN" daemon stop >/dev/null 2>&1 || true
  sh "$BIN" restore >/dev/null 2>&1 || true
fi
rm -rf "$STATE" 2>/dev/null
exit 0
