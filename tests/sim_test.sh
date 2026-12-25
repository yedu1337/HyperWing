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
  "$R/sys/block/sda/queue" \
  "$S" "$F"

printf '%s\n' -1 > "$R/sys/class/thermal/thermal_message/sconfig"
printf '1\n' > "$R/sys/class/thermal/thermal_message/boost"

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
[01] freq: 900000, volt: 78000, vsram: 78000, posdiv: 0, vaging: 0, power: 95
[02] freq: 850000, volt: 76000, vsram: 76000, posdiv: 0, vaging: 0, power: 90
[03] freq: 700000, volt: 70000, vsram: 70000, posdiv: 0, vaging: 0, power: 70
[04] freq: 500000, volt: 65000, vsram: 65000, posdiv: 0, vaging: 0, power: 50
EOF
printf '4000\n' > "$R/sys/class/leds/lcd-backlight/brightness"
printf '4095\n' > "$R/sys/class/leds/lcd-backlight/max_brightness"
printf '6000000\n' > "$R/sys/class/power_supply/battery/constant_charge_current_max"
printf '1\n' > "$R/sys/class/power_supply/battery/charging_enabled"
printf '90\n' > "$R/sys/class/power_supply/battery/capacity"
printf '380\n' > "$R/sys/class/power_supply/battery/temp"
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
cat > "$F/dumpsys" <<'EOF'
#!/bin/sh
case "$1" in
  power) echo "  mWakefulness=Awake" ;;
  *) echo "  mResumedActivity: ActivityRecord{abc u0 com.pubg.imobile/.GameActivity t1}" ;;
esac
EOF
chmod +x "$F/dumpsys"
cat > "$F/getprop" <<'EOF'
#!/bin/sh
case "$1" in
  ro.product.model) echo "22041216I" ;;
  ro.product.device) echo "xagain" ;;
  ro.build.version.release) echo "14" ;;
esac
EOF
chmod +x "$F/getprop"

hw() { PATH="$F:$PATH" HYPERWING_ROOT="$R" HYPERWING_STATE="$S" sh "$PROJ/bin/hyperwing" "$@"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
expect() { [ "$1" = "$2" ] || fail "$3 (got '$1', want '$2')"; }

hw scan >/dev/null
echo "scan ok"
expect "$(hw config get thermal_mode)" "B" "default mode"

for kv in "thermal_mode B" "helper_brightness 1" "helper_charge 1" "extra_tweaks 1"; do
  set -- $kv
  hw config set "$1" "$2" >/dev/null
done
expect "$(hw foreground)" "com.pubg.imobile (game)" "foreground game parse"
hw packages | grep -qx "com.pubg.imobile" || fail "package list missing discovered PUBG package"
hw packages | grep -qx "com.tencent.ig" || fail "package list missing installed PUBG package"

hw apply game --manual >/dev/null
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "9" "mode B sconfig"
expect "$(awk -F '	' '$1 ~ /thermal_message\/sconfig$/ {print $2}' "$S/snapshot.tsv")" "-1" "snapshot keeps boot sconfig"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "2" "mode B gpu opp 90%"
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

hw mode C >/dev/null
hw apply game --manual >/dev/null
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "10" "mode C sconfig"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "0" "mode C gpu max"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy4/scaling_min_freq")" "2000000" "mode C min 55%"
hw apply normal >/dev/null
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "0" "restore C sconfig"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy4/scaling_min_freq")" "500000" "restore C min"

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
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "9" "PUBGM variant follows selected B"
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
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "9" "watcher applied game mode"
expect "$(cat "$S/active")" "game" "watcher active game"

# Strict hold re-asserts vendor drift while gaming, without replacing the stock snapshot.
hw config set strict_hold 1 >/dev/null
printf '0\n' > "$R/sys/class/thermal/thermal_message/sconfig"
printf '850000\n' > "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq"
printf '[GPUFREQ-DEBUG] fixed OPP index is disabled\n' > "$R/proc/gpufreqv2/fix_target_opp_index"
sleep 3
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "9" "strict hold corrected sconfig drift"
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq")" "2000000" "strict hold corrected CPU max drift"
expect "$(cat "$R/proc/gpufreqv2/fix_target_opp_index")" "2" "strict hold corrected GPU drift"
expect "$(grep -c 'thermal_message/sconfig' "$S/snapshot.tsv")" "1" "strict hold did not duplicate snapshot"

# Screen off restores stock even while the game stays foreground.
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
expect "$( [ -f "$S/snapshot.tsv" ] && echo yes || echo no )" "no" "screen-off cleared snapshot"

# Screen on with game foreground re-applies gaming mode automatically.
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
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "9" "screen-on re-applied sconfig"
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

# Per-game override switches automatically, and strict_hold=auto holds Mode C only.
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

# Switching the override back to default re-applies Mode B; auto hold then leaves CPU to the thermal service.
hw config set game_mode_bgmi Default >/dev/null
expect "$(hw config get game_mode_bgmi)" "default" "override normalization is case-insensitive"
expect "$(cat "$S/active_mode")" "B" "override reset re-applies selected B while active"
expect "$(cat "$R/sys/class/thermal/thermal_message/sconfig")" "9" "override reset B sconfig"
printf '850000\n' > "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq"
sleep 3
expect "$(cat "$R/sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq")" "850000" "auto hold leaves Mode B CPU managed by thermal service"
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
