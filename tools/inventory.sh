#!/system/bin/sh
# HyperWing read-only device inventory
# Usage (on device, as root): sh inventory.sh [output-file]
# Usage (host): adb shell 'su -c "sh /data/local/tmp/inventory.sh"' > inventory.txt
# This script only reads nodes; it never writes system state.

OUT="${1:-}"
log() {
  if [ -n "$OUT" ]; then
    printf '%s\n' "$*" >> "$OUT"
  else
    printf '%s\n' "$*"
  fi
}

section() { log ""; log "## $*"; }
read_node() {
  p="$1"
  if [ -e "$p" ]; then
    v="$(cat "$p" 2>/dev/null | tr '\n' ' ' | cut -c1-240)"
    log "node $p = $v"
  fi
}
list_perm() {
  p="$1"
  if [ -e "$p" ]; then
    log "perm $(ls -ldZ "$p" 2>/dev/null || ls -ld "$p" 2>/dev/null) owner=$(stat -c '%U:%G %a' "$p" 2>/dev/null)"
  fi
}

if [ -n "$OUT" ]; then : > "$OUT" 2>/dev/null || true; fi

section "identity"
log "date=$(date 2>/dev/null)"
log "uname=$(uname -a 2>/dev/null)"
log "model=$(getprop ro.product.model 2>/dev/null) device=$(getprop ro.product.device 2>/dev/null) board=$(getprop ro.product.board 2>/dev/null) platform=$(getprop ro.board.platform 2>/dev/null)"
log "build=$(getprop ro.build.display.id 2>/dev/null) android=$(getprop ro.build.version.release 2>/dev/null) sdk=$(getprop ro.build.version.sdk 2>/dev/null)"
log "kernel=$(getprop ro.kernel.version 2>/dev/null)"
log "root_uid=$(id -u 2>/dev/null) selinux=$(getenforce 2>/dev/null)"
for r in /data/adb/ksu /data/adb/modules /data/adb/magisk; do
  [ -e "$r" ] && log "present $r"
done
[ -r /proc/modules ] && log "modules_count=$(wc -l < /proc/modules 2>/dev/null)"
log "modules=$(cat /proc/modules 2>/dev/null | awk '{print $1}' | tr '\n' ' ' | cut -c1-2000)"

section "thermal_message"
for p in /sys/class/thermal/thermal_message/*; do
  [ -e "$p" ] || continue
  b="$(basename "$p")"
  read_node "$p"
  list_perm "$p"
done
ls -la /sys/class/thermal/thermal_message 2>/dev/null | head -n 60 | while IFS= read -r l; do log "ls $l"; done

section "thermal_zones"
i=0
for z in /sys/class/thermal/thermal_zone*; do
  [ -e "$z" ] || continue
  i=$((i+1))
  [ "$i" -gt 80 ] && break
  t="$(cat "$z/type" 2>/dev/null)"
  temp="$(cat "$z/temp" 2>/dev/null)"
  pol="$(cat "$z/policy" 2>/dev/null)"
  mode="$(cat "$z/mode" 2>/dev/null)"
  log "zone $(basename "$z") type=$t temp=$temp policy=$pol mode=$mode"
done
for c in /sys/class/thermal/cooling_device*; do
  [ -e "$c" ] || continue
  log "cooling $(basename "$c") type=$(cat "$c/type" 2>/dev/null) cur=$(cat "$c/cur_state" 2>/dev/null) max=$(cat "$c/max_state" 2>/dev/null)"
done

section "cpufreq"
for p in /sys/devices/system/cpu/cpufreq/policy*; do
  [ -e "$p" ] || continue
  log "policy $(basename "$p") cpus=$(cat "$p/related_cpus" 2>/dev/null) gov=$(cat "$p/scaling_governor" 2>/dev/null) avail_gov=$(cat "$p/scaling_available_governors" 2>/dev/null)"
  log "  min=$(cat "$p/scaling_min_freq" 2>/dev/null) max=$(cat "$p/scaling_max_freq" 2>/dev/null) cpuinfo_min=$(cat "$p/cpuinfo_min_freq" 2>/dev/null) cpuinfo_max=$(cat "$p/cpuinfo_max_freq" 2>/dev/null) cur=$(cat "$p/scaling_cur_freq" 2>/dev/null)"
  log "  avail_freqs=$(cat "$p/scaling_available_frequencies" 2>/dev/null)"
  for f in "$p"/*; do
    [ -f "$f" ] || continue
    b="$(basename "$f")"
    case "$b" in
      scaling_governor|scaling_min_freq|scaling_max_freq|scaling_cur_freq|scaling_available_governors|scaling_available_frequencies|cpuinfo_min_freq|cpuinfo_max_freq|cpuinfo_cur_freq|related_cpus|affected_cpus|stats|trace|boost|time_in_state|trans_table) ;;
      *) read_node "$f" ;;
    esac
  done
done
for c in /sys/devices/system/cpu/cpu*/cpufreq; do
  [ -e "$c" ] || continue
  log "cpu $(dirname "$c" | xargs basename) gov=$(cat "$c/scaling_governor" 2>/dev/null) cur=$(cat "$c/scaling_cur_freq" 2>/dev/null)"
done
[ -r /sys/devices/system/cpu/online ] && log "online=$(cat /sys/devices/system/cpu/online 2>/dev/null)"
[ -r /sys/kernel/thermal/cpu_limits ] && read_node /sys/kernel/thermal/cpu_limits

section "gpu"
[ -d /proc/gpufreqv2 ] && ls -la /proc/gpufreqv2 2>/dev/null | while IFS= read -r l; do log "gpufreqv2 $l"; done
for p in /proc/gpufreqv2/*; do
  [ -e "$p" ] || continue
  read_node "$p"
done
[ -d /proc/gpufreq ] && for p in /proc/gpufreq/*; do [ -e "$p" ] && read_node "$p"; done
for p in /proc/gpufreqv2/fix_target_opp_index /proc/gpufreqv2/limit_table /proc/gpufreqv2/gpu_working_opp_table /proc/gpufreqv2/gpu_dvfs_enable /proc/gpufreqv2/gpufreq_debug /proc/gpufreqv2/aging_mode /proc/gpufreqv2/fix_target_freq; do
  [ -e "$p" ] && list_perm "$p"
done
for d in /sys/class/devfreq/*; do
  [ -e "$d" ] || continue
  log "devfreq $(basename "$d") name=$(cat "$d/name" 2>/dev/null) gov=$(cat "$d/governor" 2>/dev/null) cur=$(cat "$d/cur_freq" 2>/dev/null) min=$(cat "$d/min_freq" 2>/dev/null) max=$(cat "$d/max_freq" 2>/dev/null) avail=$(cat "$d/available_frequencies" 2>/dev/null | tr '\n' ' ' | cut -c1-400)"
  ls "$d" 2>/dev/null | tr '\n' ' ' | cut -c1-300 | sed 's/^/  entries /' | while IFS= read -r l; do log "$l"; done
done
for p in /sys/kernel/mali/mali0/* /sys/kernel/debug/mali/* /sys/devices/platform/*.mali/*; do
  [ -e "$p" ] || continue
  read_node "$p"
done

section "fpsgo_ppm_scheduler"
for p in /sys/kernel/fpsgo/common/* /proc/ppm/policy_status /proc/ppm/policy/ut_fix_freq_id /proc/ppm/policy/ut_fix_core_limiter /sys/module/sched_*/parameters/* /sys/kernel/sched/*; do
  [ -e "$p" ] || continue
  b="$(basename "$p")"
  case "$b" in
    enable|force_onoff|fpsgo_common|boost|boost_uclamp|cpufreq|pm_qos|debug_enable|policy_status|ut_*|*_rate_limit*|*_limit*|*boost*) read_node "$p"; list_perm "$p" ;;
  esac
done
for p in /sys/kernel/fpsgo/common/force_onoff /sys/kernel/fpsgo/common/fpsgo_enable /sys/kernel/fpsgo/common/boost_uclamp /sys/kernel/fpsgo/common/cpufreq /sys/kernel/fpsgo/common/pm_qos /sys/kernel/fpsgo/fstb/*; do
  [ -e "$p" ] && read_node "$p"
done

section "charging_power"
for p in /sys/class/power_supply/*; do
  [ -e "$p" ] || continue
  log "psu $(basename "$p") type=$(cat "$p/type" 2>/dev/null) online=$(cat "$p/online" 2>/dev/null) status=$(cat "$p/status" 2>/dev/null) capacity=$(cat "$p/capacity" 2>/dev/null) current_now=$(cat "$p/current_now" 2>/dev/null) voltage_now=$(cat "$p/voltage_now" 2>/dev/null) temp=$(cat "$p/temp" 2>/dev/null)"
  for f in "$p"/*; do
    [ -f "$f" ] || continue
    b="$(basename "$f")"
    case "$b" in
      current_max|constant_charge_current|constant_charge_current_max|constant_charge_voltage|constant_charge_voltage_max|input_current_limit|input_voltage_limit|voltage_max|voltage_min|charge_control_limit|charge_control_limit_max|charge_control_end_threshold|step_charging_enable|smart_charging|quick_charge|bc12_type|real_type|mtbf_current|sw_jeita|hw_jeita|charging_enabled|allow_charging|charger_temp|battery_temp|temperature|COOL_MODE|buck_charge|buck_current|power_off_threshold|thermal_*|limit_*|jeita*|hv_charging|charger_*|fast_charge*|boost*|turbo*|pump*|dual*|split*|vbus*|usb*|typec*|otg*|wls*|wireless*|input_suspend|master*|slave*|pd_*|pps*) read_node "$f"; list_perm "$f" ;;
      *) ;;
    esac
  done
done
for p in /sys/class/leds/lcd-backlight/* /sys/class/backlight/*/* /sys/class/leds/*/max_brightness /sys/class/leds/*/brightness; do
  [ -e "$p" ] || continue
  case "$(basename "$p")" in
    brightness|max_brightness|actual_brightness|scale|max_brightness|max_scale|thermal_limit|thermal_limit_max|thermal_brightness|dim|dim_enable|backlight*) read_node "$p"; list_perm "$p" ;;
  esac
done
for p in /sys/class/misc/mtk_charger* /sys/module/mtk_charger* /sys/kernel/charger* /proc/mtk_charger*; do
  [ -e "$p" ] && log "charger_entry $p"
done
[ -d /sys/class/misc ] && ls /sys/class/misc 2>/dev/null | tr '\n' ' ' | cut -c1-1000 | sed 's/^/misc: /' | while IFS= read -r l; do log "$l"; done

section "vendor_thermal_files"
for p in /vendor/etc/*thermal* /vendor/etc/thermal* /vendor/etc/*.conf /odm/etc/*thermal* /system/etc/*thermal* /system/vendor/etc/*thermal*; do
  [ -e "$p" ] || continue
  case "$(basename "$p")" in
    *thermal*|*fpsgo*|*perf*|*game*|*sconfig*|*mtk*)
      log "file $p size=$(stat -c '%s' "$p" 2>/dev/null)"
      head -c 160 "$p" 2>/dev/null | tr '\n' ' ' | cut -c1-160 | sed 's/^/  head /' | while IFS= read -r l; do log "$l"; done
      ;;
  esac
done
find /vendor/etc /odm/etc /vendor/bin /vendor/lib64 2>/dev/null -maxdepth 2 -iname '*thermal*' 2>/dev/null | head -n 60 | while IFS= read -r l; do log "find $l"; done

section "display_sched_io"
for p in /sys/kernel/debug/sched/* /proc/sys/kernel/sched_* /proc/sys/kernel/*sched* /sys/block/*/queue/scheduler /sys/block/*/queue/read_ahead_kb /sys/block/*/queue/iostats /sys/block/*/queue/nr_requests /sys/block/*/queue/rq_affinity /sys/block/*/queue/io_poll /sys/block/*/queue/add_random /sys/block/*/queue/rotational /sys/class/block/*/queue/scheduler; do
  [ -e "$p" ] || continue
  case "$p" in
    /sys/kernel/debug/sched/*|*/queue/scheduler|*/queue/read_ahead_kb|*/queue/iostats|*/queue/nr_requests|*/queue/rq_affinity|*/queue/io_poll) read_node "$p" ;;
    *sched_*) read_node "$p" ;;
  esac
done
for p in /proc/sys/vm/dirty_ratio /proc/sys/vm/dirty_background_ratio /proc/sys/vm/vfs_cache_pressure /proc/sys/vm/swappiness /proc/sys/vm/page-cluster /proc/sys/vm/stat_interval /proc/sys/vm/overcommit_memory /proc/sys/vm/extra_free_kbytes /proc/sys/vm/laptop_mode /proc/sys/vm/watermark_scale_factor; do
  [ -e "$p" ] && read_node "$p"
done
for p in /sys/module/workqueue/parameters/* /sys/devices/system/cpu/cpufreq/policy*/schedutil/* /sys/devices/system/cpu/cpuidle/current_governor /sys/devices/system/cpu/cpuidle/current_driver; do
  [ -e "$p" ] && read_node "$p"
done
[ -d /sys/power ] && ls /sys/power 2>/dev/null | tr '\n' ' ' | cut -c1-300 | sed 's/^/power: /' | while IFS= read -r l; do log "$l"; done

section "activity_commands_probe"
log "cmd_package=$(command -v cmd 2>/dev/null) dumpsys=$(command -v dumpsys 2>/dev/null) toybox=$(command -v toybox 2>/dev/null) id=$(command -v id 2>/dev/null)"
if command -v cmd >/dev/null 2>&1; then
  cmd activity get-foreground-activity 2>&1 | head -n 3 | while IFS= read -r l; do log "cmd_fg: $l"; done
  cmd package list packages 2>/dev/null | grep -iE 'pubg|pubgm|battlegrounds|imobile|tencent' | head -n 20 | while IFS= read -r l; do log "pkg: $l"; done
fi
if command -v dumpsys >/dev/null 2>&1; then
  dumpsys activity activities 2>/dev/null | grep -m 3 -E 'mResumedActivity|topResumedActivity|ResumedActivity' | while IFS= read -r l; do log "resumed: $(printf '%s' "$l" | cut -c1-300)"; done
fi

section "webui_root_managers"
for p in /data/adb/ksu /data/adb/modules/hyperwing /data/adb/modules/hyperwing/webroot /data/adb/ksud /data/adb/magisk /data/adb/ap /data/adb/apd; do
  [ -e "$p" ] && log "exists $p"
done
for b in /data/adb/ksu/bin/ksud /data/adb/ksud /data/adb/magisk/magisk /data/adb/ap/bin/apd; do
  [ -x "$b" ] && log "bin $b"
done
log "done"
