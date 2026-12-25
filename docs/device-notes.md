# xaga / MT6895 device notes

Target: Redmi K50i (`xaga` / `xagain`, model `22041216I`), MediaTek MT6895, last known test kernel `5.10.274-ESK-Reborn_V0.3.3-R54P1` (`4330ae6b`), Android 17, ReSukiSU v1.0.0 (KernelSU-compatible root manager).

## Confirmed from ESK kernel source research

- `CONFIG_MTK_GPUFREQ_V2=y` provides `/proc/gpufreqv2/` proc nodes:
  - `gpu_working_opp_table` lists OPPs as `[NN] freq: <kHz>, volt: ..., power: ...` (index 0 is highest frequency).
  - `fix_target_opp_index`: reading shows `fixed OPP index is disabled` when free or `fix OPP index: N` when locked; writing `-1` frees the GPU and writing a numeric index locks that OPP. HyperWing parses the read value and snapshots `-1` or `N` for exact restore.
  - `gpufreq_status` and `limit_table` exist; HyperWing avoids the debug-oriented `limit_table` interface.
- ESK `thermal_interface.c` exposes `/sys/kernel/thermal/*` attributes (`ttj`, `max_ttj`, `min_ttj`, `power_budget`, `frs_info`, `min_throttle_freq`, `sports_mode`, etc.) and does **not** define `thermal_message` / `sconfig`; that path is vendor-specific and must be probed at runtime.
- CPU default governor is `schedutil`; MediaTek HW cpufreq is modular. CPU policies are under `/sys/devices/system/cpu/cpufreq/policy*`
- No Qualcomm/OPPO/ColorOS sysfs paths are used anywhere in HyperWing.

## Runtime probe order

`bin/hyperwing probe` writes `device.env` with root-aware paths chosen only when the node exists:

1. `thermal_message/sconfig` under `/sys/class/thermal/`.
2. `/proc/gpufreqv2/fix_target_opp_index` + `gpu_working_opp_table`, else GPU `devfreq` nodes whose `name` contains `gpu` or `mali`.
3. Backlight: `/sys/class/leds/lcd-backlight/brightness` with `max_brightness`, or `/sys/class/backlight/*/brightness`, or `*panel*/brightness`.
4. Charge current: `battery/constant_charge_current_max`, `mtk-master-charger/constant_charge_current_max`, `battery/constant_charge_current`, `*/constant_charge_current_max`, `*/constant_charge_current`, or `usb/input_current_limit`; pause fallback: `battery/charging_enabled`, `battery/battery_charging_enabled`, `usb/input_suspend`, or `battery/input_suspend`.
5. Battery capacity/temp/status for diagnostics and pause-threshold logic.

`HYPERWING_ROOT` can point the engine at a fake root for offline tests; `HYPERWING_STATE` overrides the state directory.

## Verified on physical xaga (2026-12-25)

- Root inventory was run with ReSukiSU root shell (`uid=0`, SELinux enforcing). All sysfs/procfs nodes used by HyperWing were present and root-writable.
- CPU policies: `policy0` (little, hardware max 2.0 GHz), `policy4` (big, hardware max 2.85 GHz), `policy7` (prime, hardware max 2.85 GHz). Default governor is `schedutil`.
- `thermal_message/sconfig` is present and root-writable. Stock boot value is `-1`, but writing `-1` back does **not** switch `mi_thermald` out of the last profile; writing `0` restores the vendor normal profile (`thermal-normal.conf`). HyperWing therefore normalizes negative/empty snapshots to `0` on restore.
  - Writing `9` or `10` keeps the full 2.0/2.85/2.85 GHz ceiling at idle.
  - Writing `2` makes the vendor thermal service clamp `scaling_max_freq` to 1.4/2.15/2.05 GHz within ~2 s. Mode C therefore uses `10` (nolimits-style) instead of `2`.
  - Under heavy BGMI load, mode B (`sconfig 9`) still lets the vendor thermal service lower CPU ceilings as temperature rises (observed ~1.2-1.5 GHz at ~72 C zone temperature). Mode C (`sconfig 10`) held the configured floors/ceilings (1.1/1.6 GHz min, 2.0/2.85 GHz max) and GPU OPP during the same test. This is the intended B-vs-C distinction.
- `/proc/gpufreqv2/gpu_working_opp_table` has 6 OPPs: index 0 = 950 MHz, 1 = 880 MHz, 2 = 800 MHz, 3 = 610 MHz, 4 = 430 MHz, 5 = 350 MHz (index 0 is highest). `fix_target_opp_index` reads `fixed OPP index is disabled` when free and `fix OPP index: N` when locked. Mode B BGMI 90% target selected index 1; mode C 100% selected index 0; restore returned to disabled.
- Backlight is `/sys/class/leds/lcd-backlight/brightness` with `max_brightness=4095`. Brightness helper only lowers brightness when above the configured cap.
- Charger nodes: `/sys/class/power_supply/mtk-master-charger/constant_charge_current_max` (microamp units; 500000 observed) and `/sys/class/power_supply/usb/input_suspend` (root-writable pause switch). Charge helper only lowers current when above the configured cap; pause fallback uses `usb/input_suspend=1`.
- `cmd activity get-foreground-activity` is unsupported on this ROM; the `dumpsys activity activities` fallback correctly returned `com.android.launcher3` and `com.pubg.imobile`.
- `com.pubg.imobile` (BGMI) is installed and auto-discovered along with the known PUBG package list.
- Foreground watcher test: launching BGMI applied mode B (`sconfig 9`, CPU bounds, GPU OPP index 1, schedutil), and pressing Home restored the stock snapshot (CPU bounds, schedutil, GPU disabled). The initial v0.1.x restore wrote `sconfig -1` back; later testing proved `-1` leaves `mi_thermald` on the last game profile, so v0.2.4 restores `0` instead. Mode C applied `sconfig 10` and restores `0`.
- Snapshot restore verified exact for CPU min/max, schedutil limits, GPU OPP lock, and I/O tweaks. Helper brightness/charge correctly skipped writes when the current value was already below the cap.
- After CoolWing removal, `/proc/mounts` had no `CWgsm` overlays and stock xaga thermal files/vendor modules were in use.

## v0.2.0 automation live validation (isolated temp state)

Validated the new engine from `/data/local/tmp/hyperwing-v020` with `HYPERWING_STATE=/data/local/tmp/hw-v020-state` while the installed v0.1.0 watcher was paused:

- Fresh state probed all expected nodes, defaulted `strict_hold=auto`, `screen_off_restore=1`, and `game_mode_*=default`, and read `screen_on=1` from `dumpsys power`.
- Manual Mode B apply set `sconfig=9`, CPU floors/ceilings and GPU OPP index 2 (85% target); `apply normal` restored exact stock values and removed the snapshot.
- With selected mode B and `game_mode_bgmi=C`, launching BGMI automatically applied `active_mode=C`, `profile=bgmi`, `sconfig=10`, CPU floors 1.1/1.6/1.6 GHz with full 2.0/2.85/2.85 GHz ceilings, and GPU OPP index 0.
- Drifting `sconfig` to `0`, freeing the GPU, and lowering CPU bounds while BGMI was in the foreground: `strict_hold=auto` re-asserted `sconfig=10`, GPU index 0, and Mode C CPU bounds without duplicating the snapshot entry.
- Pressing Home restored normal mode (GPU free, snapshot removed) and stopped cleanly. The saved boot value `sconfig=-1` is normalized to `0` on restore in v0.2.4.
- Noted that the vendor thermal service may still clamp CPU bounds dynamically under heat; strict hold corrects target drift on the next watcher tick.

## Mode C live BGMI session findings (2026-12-25)

- Mode C ran BGMI for about 25.7 minutes (`sconfig=10`, NOLIMITS) and restored normal at 21:23:48. The vendor thermal dump switched from `NOLIMITS` to `NORMAL` at 21:23:47, consistent with the game exit / HyperWing restore transition rather than an emergency shutdown. Android reported Thermal Status 0 and no thermal warning event was found in logcat.
- The framework/vendor repeatedly reset CPU `scaling_min_freq` to hardware minimum (`450000` on policy0, `200000` on policy4) every few seconds. v0.2.4 strict hold corrected this about 170 times; v0.2.5 writes only the drifted node and throttles logging.
- Thermal load during Mode C: virtual sensor 40.6 °C at apply → 49.88 °C at exit, battery 48.6 °C, `mtktsAP` 60.6 °C, battery level 3 %. NOLIMITS still enforces its vendor temperature thresholds (around 50/51 °C `temp_state`) and never disables battery/charging protection.
- After gaming, charging the near-empty battery at ~42.6 °C triggered the kernel battery thermal step (`thermal_level 12 → 10`) and the brightness cooler (`brightness0-clone` state 70). This is stock battery/charging safety behavior and cannot safely be disabled.

## HYPER AI analysis

See `docs/hyper-ai-comparison.md` for the archive analysis, compatibility findings on xaga, mechanisms adopted into HyperWing, and risky mechanisms deliberately left out.

## History and boundaries

- CoolWing v6 (`CWgsm`) was inspected and found unsafe to flash as-is (Qualcomm/OPPO hard-coded paths, third-party scripts, ad/promotion links, unsafe stubs). HyperWing does not include or execute any of its files.
- OctWing and GamWing were inspected for ideas only; HyperWing does not include their unsafe panic/log/fsync/SQLite or Qualcomm tweaks.
- HYPER AI (Chozen ROM) was inspected for automation ideas only; HyperWing does not include its binaries, ROM gate, thermal-service overrides, bundled APK, CDN WebUI, or destructive behaviors.
- `themes`/charging/GPU behavior is conservative: only nodes that exist and are writable are touched, always snapshotted first.
