#!/bin/sh
# Offline simulation test for HyperWing's shell engine using fake sysfs nodes.
# Usage: sh tests/sim_test.sh
set -eu
PROJ=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
T=$(mktemp -d "${TMPDIR:-/tmp}/hwtest.XXXXXX")
trap 'rm -rf "$T"' EXIT
R=$T/root
S=$T/state
F=$T/fakebin
mkdir -p "$R/sys/class/thermal/thermal_message" \
  "$R/sys/devices/system/cpu/cpufreq/policy0/schedutil" \
  "$R/sys/devices/system/cpu/cpufreq/policy4/schedutil" \
  "$R/proc/gpufreqv2" \
  "$R/sys/class/leds/lcd-backlight" \
  "$R/sys/class/power_supply/battery" \
  "$R/sys/kernel/thermal" \
  "$R/sys/class/thermal/thermal_zone0" \
  "$R/sys/class/thermal/thermal_zone1" \
  "$R/sys/class/thermal/cooling_device0" \
  "$R/sys/class/thermal/cooling_device1" \
  "$R/sys/block/sda/queue" \
  "$S" "$F"

printf '%s\n' -1 > "$R/sys/class/thermal/thermal_message/sconfig"
printf '1\n' > "$R/sys/class/thermal/thermal_message/boost"
printf '40500\n' > "$R/sys/class/thermal/thermal_message/board_sensor_temp"
printf 'mtktsAP\n' > "$R/sys/class/thermal/thermal_zone0/type"
printf '40000\n' > "$R/sys/class/thermal/thermal_zone0/temp"
printf 'charger_therm\n' > "$R/sys/class/thermal/thermal_zone1/type"
printf '35000\n' > "$R/sys/class/thermal/thermal_zone1/temp"
printf 'battery\n' > "$R/sys/class/thermal/cooling_device0/type"
printf '0\n' > "$R/sys/class/thermal/cooling_device0/cur_state"
printf 'thermal-cpufreq-0\n' > "$R/sys/class/thermal/cooling_device1/type"
printf '2\n' > "$R/sys/class/thermal/cooling_device1/cur_state"

mkpol() {
  d=$1; hw=$2; freqs=$3
  mkdir -p "$d/schedutil"
  printf '%s\n' "$hw" > "$d/cpuinfo_max_freq"
  printf '%s\n' "$freqs" > "$d/scaling_available_frequencies"
  printf '%s\n' "$freqs" | awk '{print $1}' > "$d/scaling_min_freq"
  printf '%s\n' "$hw" > "$d/scaling_max_freq"
  printf 'schedutil\n' > "$d/scaling_governor"
  printf '500\n' > "$d/schedutil/up_rate_limit_us"
  printf '10000\n' > "$d/schedutil/down_rate_limit_us"
}
mkpol "$R/sys/devices/system/cpu/cpufreq/policy0" 2000000 "400000 800000 1200000 1600000 2000000"
mkpol "$R/sys/devices/system/cpu/cpufreq/policy4" 2850000 "500000 1000000 1500000 2000000 2400000 2850000"

printf '[GPUFREQ-DEBUG] fixed OPP index is disabled\n' > "$R/proc/gpufreqv2/fix_target_opp_index"
cat > "$R/proc/gpufreqv2/gpu_working_opp_table" <<'EOF'
[00] freq: 950000, volt: 80000, vsram: 80000, posdiv: 0, vaging: 0, power: 100
[01] freq: 880000, volt: 78000, vsram: 78000, posdiv: 0, vaging: 0, power: 95
[02] freq: 800000, volt: 76000, vsram: 76000, posdiv: 0, vaging: 0, power: 90
[03] freq: 610000, volt: 70000, vsram: 70000, posdiv: 0, vaging: 0, power: 70
[04] freq: 430000, volt: 65000, vsram: 65000, posdiv: 0, vaging: 0, power: 50
[05] freq: 350000, volt: 60000, vsram: 60000, posdiv: 0, vaging: 0, power: 40
EOF
cat > "$R/proc/gpufreqv2/stack_working_opp_table" <<'EOF'
[00] freq: 852000, volt: 67500, vsram: 75000, posdiv: 2, vaging: 0, power: 1691
[01] freq: 845000, volt: 66875, vsram: 75000, posdiv: 2, vaging: 0, power: 1638
[02] freq: 837000, volt: 66875, vsram: 75000, posdiv: 2, vaging: 0, power: 1622
[03] freq: 830000, volt: 66250, vsram: 75000, posdiv: 2, vaging: 0, power: 1570
[04] freq: 822000, volt: 66250, vsram: 75000, posdiv: 2, vaging: 0, power: 1554
[05] freq: 815000, volt: 65625, vsram: 75000, posdiv: 2, vaging: 0, power: 1520
[06] freq: 807000, volt: 65625, vsram: 75000, posdiv: 2, vaging: 0, power: 1504
[07] freq: 800000, volt: 65000, vsram: 75000, posdiv: 2, vaging: 0, power: 1455
[08] freq: 773000, volt: 65000, vsram: 75000, posdiv: 2, vaging: 0, power: 1410
[09] freq: 747000, volt: 64375, vsram: 75000, posdiv: 2, vaging: 0, power: 1334
[10] freq: 721000, volt: 64375, vsram: 75000, posdiv: 2, vaging: 0, power: 1289
[11] freq: 695000, volt: 63750, vsram: 75000, posdiv: 2, vaging: 0, power: 1230
[12] freq: 668000, volt: 63750, vsram: 75000, posdiv: 2, vaging: 0, power: 1185
[13] freq: 642000, volt: 63125, vsram: 75000, posdiv: 2, vaging: 0, power: 1115
[14] freq: 616000, volt: 63125, vsram: 75000, posdiv: 2, vaging: 0, power: 1071
[15] freq: 590000, volt: 62500, vsram: 75000, posdiv: 2, vaging: 0, power: 1004
[16] freq: 504000, volt: 59375, vsram: 75000, posdiv: 2, vaging: 0, power: 785
[17] freq: 436000, volt: 56875, vsram: 75000, posdiv: 2, vaging: 0, power: 618
[18] freq: 368000, volt: 54375, vsram: 75000, posdiv: 3, vaging: 0, power: 487
[19] freq: 219000, volt: 48750, vsram: 75000, posdiv: 3, vaging: 0, power: 246
EOF
cat > "$R/proc/gpufreqv2/limit_table" <<'EOF'
[id]          [name]  [priority]  [ceiling]  [floor]  [c_enable]  [f_enable]
   2      THERMAL_AP           7          0       -1           1           1
EOF
printf '4000\n' > "$R/sys/class/leds/lcd-backlight/brightness"
printf '4095\n' > "$R/sys/class/leds/lcd-backlight/max_brightness"
printf '6000000\n' > "$R/sys/class/power_supply/battery/constant_charge_current_max"
printf '1\n' > "$R/sys/class/power_supply/battery/charging_enabled"
printf '90\n' > "$R/sys/class/power_supply/battery/capacity"
printf '380\n' > "$R/sys/class/power_supply/battery/temp"
printf 'Charging\n' > "$R/sys/class/power_supply/battery/status"
printf -- '-138000\n' > "$R/sys/class/power_supply/battery/current_now"
cat > "$R/proc/gpufreqv2/gpufreq_status" <<'EOF'
[GPUFREQ-DEBUG] Current Status of GPUFREQ
[GPU-OPP]       Index: 0, Freq: 950000, Volt: 80000, Vsram: 75000
[STACK-OPP]     Index: 0, Freq: 852000, Volt: 67500, Vsram: 75000
EOF
printf '0\n' > "$R/sys/kernel/thermal/is_cpu_limit"
printf '0\n' > "$R/sys/kernel/thermal/is_gpu_limit"
printf '40000,852000,852000\n' > "$R/sys/kernel/thermal/gpu_info"
printf '666666666,666666666,2000000,2850000,450000,500000,2000000,2850000\n' > "$R/sys/kernel/thermal/cpu_info"
printf '128\n' > "$R/sys/block/sda/queue/read_ahead_kb"
printf '1\n' > "$R/sys/block/sda/queue/rq_affinity"

cat > "$F/cmd" <<'EOF'
#!/bin/sh
case "$1 $2" in
  "activity get-foreground-activity") echo "com.pubg.imobile/.GameActivity" ;;
  "package list") echo "package:com.pubg.imobile"; echo "package:com.tencent.ig"; echo "package:com.android.chrome" ;;
  "notification post") : ;;
  *) : ;;
esac
EOF
chmod +x "$F/cmd"
cat > "$F/dumpsys" <<EOF
#!/bin/sh
echo "\$1" >> "$S/dumpsys.called"
case "\$1" in
  power) echo "  mWakefulness=Awake" ;;
  *) echo "  mResumedActivity: ActivityRecord{abc u0 com.pubg.imobile/.GameActivity t1}" ;;
esac
EOF
chmod +x "$F/dumpsys"
printf 'running\n' > "$S/mi_thermald.state"
cat > "$F/getprop" <<EOF
#!/bin/sh
case "\$1" in
  ro.product.model) echo "22041216I" ;;
  ro.product.device) echo "xagain" ;;
  ro.build.version.release) echo "14" ;;
  init.svc.mi_thermald) cat "$S/mi_thermald.state" 2>/dev/null || echo stopped ;;
esac
EOF
chmod +x "$F/getprop"
cat > "$F/stop" <<EOF
#!/bin/sh
echo "stop \$1" >> "$S/thermald.calls"
[ "\$1" = mi_thermald ] && echo stopped > "$S/mi_thermald.state"
exit 0
EOF
chmod +x "$F/stop"
cat > "$F/start" <<EOF
#!/bin/sh
echo "start \$1" >> "$S/thermald.calls"
[ "\$1" = mi_thermald ] && echo running > "$S/mi_thermald.state"
exit 0
EOF
chmod +x "$F/start"

hw() { PATH="$F:$PATH" HYPERWING_ROOT="$R" HYPERWING_STATE="$S" sh "$PROJ/bin/hyperwing" "$@"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
expect() { [ "$1" = "$2" ] || fail "$3 (got '$1', want '$2')"; }

hw scan >/dev/null
echo "scan ok"
# Stale device.env from an older module version must be re-probed automatically.
sed -i "s/^PROBE_VERSION=.*/PROBE_VERSION='v0.0.0'/" "$S/device.env"
hw status >/dev/null
grep -q "^GPU_STACK_TABLE='" "$S/device.env" || fail "stale probe did not refresh stack table path"
if grep -q "^PROBE_VERSION='v0.0.0'" "$S/device.env"; then fail "stale probe version was not refreshed"; fi
expect "$(hw config get thermal_mode)" "B" "default mode"
# The WebUI state refresh must stay fast and not call dumpsys on every poll.
rm -f "$S/dumpsys.called"
hw ui-state >/dev/null
expect "$( [ -f "$S/dumpsys.called" ] && echo yes || echo no )" "no" "ui-state invoked dumpsys"
expect "$(hw ui-state | sed -n 's/^screen_on=//p')" "1" "ui-state screen on"
printf '0\n' > "$R/sys/class/leds/lcd-backlight/brightness"
expect "$(hw ui-state | sed -n 's/^screen_on=//p')" "0" "ui-state screen off from backlight"
printf '4000\n' > "$R/sys/class/leds/lcd-backlight/brightness"

for kv in "thermal_mode B" "helper_brightness 1" "helper_charge 1" "extra_tweaks 1"; do
  set -- $kv
  hw config set "$1" "$2" >/dev/null
done
expect "$(hw foreground)" "com.pubg.imobile (game)" "foreground game parse"
hw packages | grep -qx "com.pubg.imobile" || fail "package list missing discovered PUBG package"
hw packages | grep -qx "com.tencent.ig" || fail "package list missing installed PUBG package"

hw apply game --manual >/dev/null
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "mode B sconfig"
expect "$(awk -F '	' '$1 ~ /thermal_message\/sconfig$/ {print $2}' "$S/snapshot.tsv")" "-1" "snapshot keeps boot sconfig"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "8" "mode B gpu stack opp 90%"
grep -q 'telemetry\[apply\] mode=B profile=bgmi' "$S/hyperwing.log" || fail "apply telemetry missing"
grep -q 'thermal_ap=0' "$S/hyperwing.log" || fail "apply telemetry missing thermal_ap"
grep -q 'mtktsAP=40C charger=35C' "$S/hyperwing.log" || fail "apply telemetry missing thermal zones"
grep -q 'gpu_cur=852000' "$S/hyperwing.log" || fail "apply telemetry missing GPU current frequency"
grep -q 'cooling=thermal-cpufreq-0:2' "$S/hyperwing.log" || fail "apply telemetry missing cooling states"
expect "$(cat "$R/sys/class/leds/lcd-backlight/brightness")" "2866" "brightness cap 70%"
expect "$(cat "$R/sys/class/power_supply/battery/constant_charge_current_max")" "1500000" "charge current cap"
expect "$(cat "$R/sys/block/sda/queue/read_ahead_kb")" "512" "read_ahead"
expect "$(cat "$R/sys/block/sda/queue/rq_affinity")" "2" "rq_affinity"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq")" "800000" "policy0 min 40% (bgmi override)"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy4/scaling_min_freq")" "1500000" "policy4 min bgmi 40%"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq")" "2000000" "policy0 max"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/schedutil/down_rate_limit_us")" "20000" "schedutil down"

hw apply normal >/dev/null
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "0" "restore -1 sconfig as normal profile 0"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "-1" "restore gpu marker"
expect "$(cat "$R/sys/class/leds/lcd-backlight/brightness")" "4000" "restore brightness"
expect "$(cat "$R/sys/class/power_supply/battery/constant_charge_current_max")" "6000000" "restore charge"
expect "$(cat "$R/sys/block/sda/queue/read_ahead_kb")" "128" "restore read_ahead"
expect "$(cat "$R/sys/block/sda/queue/rq_affinity")" "1" "restore rq_affinity"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq")" "400000" "restore min"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq")" "2000000" "restore max"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/schedutil/up_rate_limit_us")" "500" "restore up"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/schedutil/down_rate_limit_us")" "10000" "restore down"
expect "$( [ -f "$S/snapshot.tsv" ] && echo yes || echo no )" "no" "snapshot cleared"

expect "$(cat "$S/mi_thermald.state")" "running" "mode B did not touch vendor mi_thermald"
hw mode C >/dev/null
hw apply game --manual >/dev/null
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "mode C sconfig"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "0" "mode C gpu max"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy4/scaling_min_freq")" "2000000" "mode C min 55%"
expect "$(cat "$S/mi_thermald.state")" "stopped" "mode C paused vendor mi_thermald"
grep -q '^stop mi_thermald$' "$S/thermald.calls" || fail "mode C did not call stop mi_thermald"
grep -q 'Mode C: paused vendor mi_thermald (restored on exit)' "$S/hyperwing.log" || fail "mode C pause not logged"
expect "$(hw ui-state | sed -n 's/^vendor_thermal=//p')" "paused" "ui-state reports vendor thermal paused"
hw apply normal >/dev/null
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "0" "restore C sconfig"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy4/scaling_min_freq")" "500000" "restore C min"
expect "$(cat "$S/mi_thermald.state")" "running" "restore C restarted vendor mi_thermald"
grep -q '^start mi_thermald$' "$S/thermald.calls" || fail "restore C did not call start mi_thermald"
grep -q 'vendor mi_thermald resumed' "$S/hyperwing.log" || fail "vendor thermal resume not logged"
expect "$(hw ui-state | sed -n 's/^vendor_thermal=//p')" "active" "ui-state reports vendor thermal active"

# Mode A must not touch sconfig/min/max/GPU.
hw mode A >/dev/null
hw config set helper_gpu 0 >/dev/null
hw apply game --manual >/dev/null
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "0" "mode A sconfig stock"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy4/scaling_min_freq")" "500000" "mode A min stock"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "-1" "mode A gpu stock"
hw apply normal >/dev/null

# Mode B with helper_gpu=0 leaves GPU untouched.
hw mode B >/dev/null
hw config set helper_gpu 0 >/dev/null
hw apply game --manual >/dev/null
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "-1" "helper_gpu off leaves GPU"
hw apply normal >/dev/null
hw config set helper_gpu 1 >/dev/null

# Per-game thermal mode override: BGMI uses C while other variants follow selected B.
if hw config set game_mode_bgmi X >/dev/null 2>&1; then fail "invalid game mode override accepted"; fi
expect "$(hw config get strict_hold)" "auto" "default strict_hold auto"
expect "$(hw config get screen_off_restore)" "1" "default screen_off_restore on"
hw mode B >/dev/null
hw config set game_mode_bgmi C >/dev/null
hw apply game --manual >/dev/null
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "BGMI override mode C sconfig"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "0" "BGMI override C gpu max"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy4/scaling_min_freq")" "2000000" "BGMI override C min 55%"
expect "$(cat "$S/active_mode")" "C" "BGMI active mode override recorded"
hw apply normal >/dev/null
cat > "$F/cmd" <<'EOF'
#!/bin/sh
case "$1 $2" in
  "activity get-foreground-activity") echo "com.tencent.ig/.GameActivity" ;;
  "package list") echo "package:com.pubg.imobile"; echo "package:com.tencent.ig" ;;
  "notification post") : ;;
  *) : ;;
esac
EOF
chmod +x "$F/cmd"
hw apply game --manual >/dev/null
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "PUBGM variant follows selected B"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "10" "PUBGM variant mode B gpu stack opp 85%"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy4/scaling_min_freq")" "1000000" "PUBGM variant profile floor 35%"
hw apply normal >/dev/null
hw config set game_mode_bgmi default >/dev/null
cat > "$F/cmd" <<'EOF'
#!/bin/sh
case "$1 $2" in
  "activity get-foreground-activity") echo "com.pubg.imobile/.GameActivity" ;;
  "package list") echo "package:com.pubg.imobile"; echo "package:com.tencent.ig" ;;
  "notification post") : ;;
  *) : ;;
esac
EOF
chmod +x "$F/cmd"

# Watcher auto enter/exit, strict hold, screen-off restore test
hw config set watch_interval 1 >/dev/null
hw config set debounce_exit 1 >/dev/null
hw daemon start >/dev/null
sleep 2
expect "$(hw config get thermal_mode)" "B" "mode B before watch"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "watcher applied game mode"
expect "$(cat "$S/active")" "game" "watcher active game"

# Strict hold re-asserts vendor drift while gaming, without replacing the stock snapshot.
hw config set strict_hold 1 >/dev/null
printf '0\n' > "$R/sys/class/thermal/thermal_message/sconfig"
printf '850000\n' > "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq"
printf '[GPUFREQ-DEBUG] fixed OPP index is disabled\n' > "$R/proc/gpufreqv2/fix_target_opp_index"
sleep 3
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "strict hold corrected sconfig drift"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq")" "2000000" "strict hold corrected CPU max drift"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "8" "strict hold corrected GPU drift"
expect "$(grep -c 'thermal_message/sconfig' "$S/snapshot.tsv")" "1" "strict hold did not duplicate snapshot"

# Heat guard: hot VS releases forced CPU/GPU/sconfig; stays active until hysteresis clears.
printf '49000\n' > "$R/sys/class/thermal/thermal_message/board_sensor_temp"
sleep 3
expect "$( [ -f "$S/hold_guard" ] && echo yes || echo no )" "yes" "heat guard entered on hot VS"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "0" "heat guard restored vendor normal sconfig"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "-1" "heat guard released GPU lock"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq")" "400000" "heat guard released CPU floor"
grep -q 'heat guard active' "$S/hyperwing.log" || fail "heat guard entry not logged"
printf '48000\n' > "$R/sys/class/thermal/thermal_message/board_sensor_temp"
sleep 3
expect "$( [ -f "$S/hold_guard" ] && echo yes || echo no )" "yes" "heat guard hysteresis holds until cooled"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "0" "heat guard keeps vendor normal while warm"
printf '46000\n' > "$R/sys/class/thermal/thermal_message/board_sensor_temp"
sleep 3
expect "$( [ -f "$S/hold_guard" ] && echo yes || echo no )" "no" "heat guard cleared after cooling"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "heat guard resumed gaming sconfig"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "8" "heat guard resumed GPU lock"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq")" "800000" "heat guard resumed CPU floor"
grep -q 'heat guard cleared' "$S/hyperwing.log" || fail "heat guard clear not logged"
# Battery temperature guard entry and recovery.
printf '460\n' > "$R/sys/class/power_supply/battery/temp"
sleep 3
expect "$( [ -f "$S/hold_guard" ] && echo yes || echo no )" "yes" "heat guard entered on hot battery"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "0" "battery heat guard restored vendor normal sconfig"
grep -q 'battery=46C' "$S/hyperwing.log" || fail "battery heat guard reason not logged"
printf '380\n' > "$R/sys/class/power_supply/battery/temp"
sleep 3
expect "$( [ -f "$S/hold_guard" ] && echo yes || echo no )" "no" "battery heat guard cleared after cooling"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "battery heat guard resumed gaming sconfig"
printf '40500\n' > "$R/sys/class/thermal/thermal_message/board_sensor_temp"

# Screen off restores stock even while the game stays foreground.
printf '0\n' > "$R/sys/class/leds/lcd-backlight/brightness"
cat > "$F/dumpsys" <<'EOF'
#!/bin/sh
case "$1" in
  power) echo "  mWakefulness=Asleep" ;;
  *) echo "  mResumedActivity: ActivityRecord{abc u0 com.pubg.imobile/.GameActivity t1}" ;;
esac
EOF
chmod +x "$F/dumpsys"
sleep 3
expect "$(cat "$S/active")" "normal" "screen-off restored normal mode"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "0" "screen-off restored sconfig"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq")" "400000" "screen-off restored CPU min"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq")" "2000000" "screen-off restored CPU max"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "-1" "screen-off restored GPU"
expect "$(cat "$R/sys/class/leds/lcd-backlight/brightness")" "0" "screen-off did not turn backlight node on while restoring"
expect "$( [ -f "$S/snapshot.tsv" ] && echo yes || echo no )" "no" "screen-off cleared snapshot"

# Screen on with game foreground re-applies gaming mode automatically.
printf '4000\n' > "$R/sys/class/leds/lcd-backlight/brightness"
cat > "$F/dumpsys" <<'EOF'
#!/bin/sh
case "$1" in
  power) echo "  mWakefulness=Awake" ;;
  *) echo "  mResumedActivity: ActivityRecord{abc u0 com.pubg.imobile/.GameActivity t1}" ;;
esac
EOF
chmod +x "$F/dumpsys"
sleep 3
expect "$(cat "$S/active")" "game" "screen-on re-applied game mode"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "screen-on re-applied sconfig"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_min_freq")" "800000" "screen-on re-applied CPU floor"

# Make foreground report launcher
cat > "$F/cmd" <<'EOF'
#!/bin/sh
case "$1 $2" in
  "activity get-foreground-activity") echo "com.miui.home/.Launcher" ;;
  "package list") echo "package:com.pubg.imobile" ;;
  "notification post") : ;;
  *) : ;;
esac
EOF
chmod +x "$F/cmd"
sleep 3
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "0" "watcher restored normal"
expect "$(cat "$S/active")" "normal" "watcher active normal"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq")" "2000000" "final restore CPU max"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "-1" "final restore GPU"

# Per-game override switches automatically, and strict_hold=auto holds Relaxed/Extreme modes.
hw config set strict_hold auto >/dev/null
hw config set game_mode_bgmi C >/dev/null
cat > "$F/cmd" <<'EOF'
#!/bin/sh
case "$1 $2" in
  "activity get-foreground-activity") echo "com.pubg.imobile/.GameActivity" ;;
  "package list") echo "package:com.pubg.imobile"; echo "package:com.tencent.ig" ;;
  "notification post") : ;;
  *) : ;;
esac
EOF
chmod +x "$F/cmd"
sleep 3
expect "$(cat "$S/active")" "game" "override watcher entered game"
expect "$(cat "$S/active_mode")" "C" "override watcher applied C automatically"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "override watcher C sconfig"
printf '0\n' > "$R/sys/class/thermal/thermal_message/sconfig"
printf '1600000\n' > "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq"
printf '[GPUFREQ-DEBUG] fixed OPP index is disabled\n' > "$R/proc/gpufreqv2/fix_target_opp_index"
sleep 3
expect "$(cat "$S/active_mode")" "C" "auto hold keeps C active"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "auto hold C corrects sconfig drift"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq")" "2000000" "auto hold C corrects CPU drift"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "0" "auto hold C corrects GPU drift"
expect "$(cat "$S/mi_thermald.state")" "stopped" "watcher mode C paused vendor mi_thermald"
expect "$(hw ui-state | sed -n 's/^vendor_thermal=//p')" "paused" "ui-state reports paused in watcher mode C"

# Mode C skips the heat guard: hot phone does not trigger guard or release boost.
printf '52000\n' > "$R/sys/class/thermal/thermal_message/board_sensor_temp"
printf '480\n' > "$R/sys/class/power_supply/battery/temp"
sleep 3
expect "$( [ -f "$S/hold_guard" ] && echo yes || echo no )" "no" "Mode C skipped heat guard"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "Mode C kept sconfig while hot"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "0" "Mode C kept GPU lock while hot"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy4/scaling_min_freq")" "2000000" "Mode C kept CPU floor while hot"
printf '40500\n' > "$R/sys/class/thermal/thermal_message/board_sensor_temp"
printf '380\n' > "$R/sys/class/power_supply/battery/temp"

# Screen-off restore in Mode C restarts vendor mi_thermald; waking re-enters C and pauses it again.
printf '0\n' > "$R/sys/class/leds/lcd-backlight/brightness"
sleep 3
expect "$(cat "$S/active")" "normal" "Mode C screen-off restored normal mode"
expect "$(cat "$S/mi_thermald.state")" "running" "Mode C screen-off restarted vendor mi_thermald"
expect "$(hw ui-state | sed -n 's/^vendor_thermal=//p')" "active" "ui-state active after Mode C screen-off"
printf '4000\n' > "$R/sys/class/leds/lcd-backlight/brightness"
sleep 3
expect "$(cat "$S/active_mode")" "C" "screen-on re-entered Mode C"
expect "$(cat "$S/mi_thermald.state")" "stopped" "screen-on Mode C paused vendor mi_thermald again"
expect "$(hw ui-state | sed -n 's/^vendor_thermal=//p')" "paused" "ui-state paused after screen-on Mode C"

# Switching the override back to default re-applies Mode B; auto hold keeps Mode B steady too.
hw config set game_mode_bgmi Default >/dev/null
expect "$(hw config get game_mode_bgmi)" "default" "override normalization is case-insensitive"
expect "$(cat "$S/active_mode")" "B" "override reset re-applies selected B while active"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "override reset B sconfig"
expect "$(cat "$S/mi_thermald.state")" "running" "override reset B restarted vendor mi_thermald"
expect "$(hw ui-state | sed -n 's/^vendor_thermal=//p')" "active" "ui-state reports vendor thermal active after B"
printf '850000\n' > "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq"
sleep 3
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq")" "2000000" "auto hold keeps Mode B CPU steady"
cat > "$F/cmd" <<'EOF'
#!/bin/sh
case "$1 $2" in
  "activity get-foreground-activity") echo "com.miui.home/.Launcher" ;;
  "package list") echo "package:com.pubg.imobile" ;;
  "notification post") : ;;
  *) : ;;
esac
EOF
chmod +x "$F/cmd"
sleep 3
expect "$(cat "$S/active")" "normal" "final watcher exit after override tests"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "0" "final override restore sconfig"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq")" "2000000" "final override restore CPU max"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "-1" "final override restore GPU"
hw daemon stop >/dev/null

echo "ALL SIM TESTS PASSED"
