#!/system/bin/sh
# HyperWing installer (Magisk / KernelSU / APatch / other root managers).
# Self-contained shell engine + local WebUI; no system mounts or downloads.

if ! command -v ui_print >/dev/null 2>&1; then
  ui_print() { printf '%s\n' "$1"; }
fi

ui_print "- HyperWing v0.2.14"
ui_print "- Target: Redmi K50i (xaga / xagain, model 22041216I, MT6895)"
ui_print "- Set once and forget: auto-detects games, tunes on launch, restores on exit."

DEV=$(getprop ro.product.device 2>/dev/null)
MODEL=$(getprop ro.product.model 2>/dev/null)
ui_print "- Detected device: ${MODEL:-unknown} / ${DEV:-unknown}"
case "$DEV $MODEL" in
  *xaga*|*xagain*|*22041216I*) ;;
  *) ui_print "- Note: this build is tuned for xaga but probes every node safely at runtime." ;;
esac

if [ -z "${MODPATH:-}" ]; then
  MODPATH=$(CDPATH= cd -- "$(dirname -- "$0")" 2>/dev/null && pwd)
fi

chmod 755 "$MODPATH" 2>/dev/null || true
chmod 755 "$MODPATH/bin/hyperwing" 2>/dev/null || true
chmod 755 "$MODPATH/tools/inventory.sh" 2>/dev/null || true
for s in customize.sh post-fs-data.sh service.sh uninstall.sh action.sh; do
  [ -f "$MODPATH/$s" ] && chmod 755 "$MODPATH/$s" 2>/dev/null
done
chmod 644 "$MODPATH/module.prop" 2>/dev/null || true
if [ -d "$MODPATH/config" ]; then
  find "$MODPATH/config" -type f -exec chmod 644 {} + 2>/dev/null || true
fi
chown -R 0:0 "$MODPATH" 2>/dev/null || true

# State/config overrides live outside the module dir and survive updates.
mkdir -p /data/adb/hyperwing 2>/dev/null
chmod 700 /data/adb/hyperwing 2>/dev/null || true
chown 0:0 /data/adb/hyperwing 2>/dev/null || true

# Flush module files to disk before returning. Some devices use f2fs with
# fsync_mode=nobarrier; rebooting right after an update or install can
# otherwise leave the new files present but zero-filled.
sync 2>/dev/null || true

ui_print "- Installation complete. Reboot, start a PUBG Mobile variant, or open WebUI."
ui_print "- CLI: su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing status'"
