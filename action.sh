#!/system/bin/sh
# HyperWing action button: show status and try to open the WebUI when a WebUI host is installed.

SELF_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" 2>/dev/null && pwd)
MODDIR=$SELF_DIR
BIN="$MODDIR/bin/hyperwing"
STATE=/data/adb/hyperwing

if [ -f "$BIN" ]; then
  sh "$BIN" status 2>/dev/null
fi

open_webui() {
  command -v pm >/dev/null 2>&1 || return 1
  command -v am >/dev/null 2>&1 || return 1
  _pkgs=$(pm list packages 2>/dev/null)
  case "$_pkgs" in
    *package:io.github.a13e300.ksuwebui*)
      am start -n "io.github.a13e300.ksuwebui/.WebUIActivity" -e id "hyperwing" >/dev/null 2>&1 && return 0
      ;;
  esac
  case "$_pkgs" in
    *package:com.dergoogler.mmrl*)
      am start -n "com.dergoogler.mmrl/.ui.activity.webui.WebUIActivity" -e MOD_ID "hyperwing" >/dev/null 2>&1 && return 0
      ;;
  esac
  return 1
}

if open_webui; then
  echo "[HyperWing] WebUI opened."
else
  echo "[HyperWing] Open this module's WebUI from your root manager (KernelSU/APatch/MMRL host)."
  echo "[HyperWing] Terminal fallback: su -c 'sh $BIN status'"
fi
exit 0
