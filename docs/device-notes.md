# xaga / MT6895 device notes

Target: Redmi K50i (`xaga` / `xagain`, model `22041216I`), MediaTek MT6895, last known test kernel `5.10.274-ESK-Reborn_V0.3.3-R54P1` (`4330ae6b`), Android 17, ReSukiSU v1.0.0 (KernelSU-compatible root manager).

## Confirmed from ESK kernel source research

- `CONFIG_MTK_GPUFREQ_V2=y` provides `/proc/gpufreqv2/` proc nodes:
  - `gpu_working_opp_table` lists the 6 logical GPU OPPs as `[NN] freq: <kHz>, volt: ..., power: ...` (index 0 is highest frequency: 950/880/800/610/430/350 MHz on xaga).
  - `stack_working_opp_table` lists the dual-buck **STACK OPP** work table. On xaga it contained 20 working entries from index 0 = 852 MHz down to index 19 = 219 MHz (kernel stack index space is 0..39). ESK `fix_target_opp_index` calls `gpufreq_fix_target_oppidx(TARGET_DEFAULT, value)` → `__gpufreq_fix_target_oppidx_stack()`, so the written value is a **STACK OPP index**, not a `gpu_working_opp_table` index. v0.2.6 and earlier wrongly indexed the 6-entry GPU table; v0.2.7 selects from `stack_working_opp_table` (85% → index 10 ≈ 721 MHz, 90% → index 8 ≈ 773 MHz, 100% → index 0 = 852 MHz).
  - `fix_target_opp_index`: reading shows `fixed OPP index is disabled` when free or `fix OPP index: N` when locked; writing `-1` frees the GPU and writing a numeric stack index locks that STACK OPP. HyperWing parses the read value and snapshots `-1` or `N` for exact restore.
  - `gpufreq_status` reports current `[GPU-OPP]` and `[STACK-OPP]` index/frequency; used only for read-only telemetry. `limit_table` reports the `THERMAL_AP` ceiling; HyperWing reads it for telemetry only and never writes it.
  - A fixed STACK OPP uses `__gpufreq_generic_commit_stack(..., DVFS_DEBUG_KEEP)` and wins over `gpuppm` thermal limit tables, including `THERMAL_AP`. Verified from ESK source and live `gpufreq_status`: while fixed at 880/852 MHz, `THERMAL_AP ceiling=39` did not reduce the fixed clock. Once fixed OPP is released (`-1`), vendor `THERMAL_AP` can immediately drop the GPU to its ceiling (down to index 19 / 219 MHz when active). This is why v0.2.7 added the heat guard to release the GPU lock at ~49 °C VS / ~46 °C battery.
- ESK `thermal_interface.c` exposes `/sys/kernel/thermal/*` attributes (`ttj`, `max_ttj`, `min_ttj`, `power_budget`, `frs_info`, `min_throttle_freq`, `sports_mode`, etc.) and does **not** define `thermal_message` / `sconfig`; that path is vendor-specific and must be probed at runtime.
- CPU default governor is `schedutil`; MediaTek HW cpufreq is modular. CPU policies are under `/sys/devices/system/cpu/cpufreq/policy*`
- No Qualcomm/OPPO/ColorOS sysfs paths are used anywhere in HyperWing.

## Runtime probe order

`bin/hyperwing probe` writes `device.env` with root-aware paths chosen only when the node exists. It records `PROBE_ROOT` and `PROBE_VERSION`; v0.2.8+ automatically re-probes when the module version changes so upgraded installs pick up newly probed nodes without a manual rescan:

1. `thermal_message/sconfig` under `/sys/class/thermal/`.
2. `/proc/gpufreqv2/fix_target_opp_index` + `stack_working_opp_table` (preferred) / `gpu_working_opp_table` (fallback), else GPU `devfreq` nodes whose `name` contains `gpu` or `mali`.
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
  - Under heavy BGMI load in the v0.2.4–v0.2.6 tests, mode B (`sconfig 9`) let the vendor thermal service lower CPU ceilings as temperature rose (observed ~1.2-1.5 GHz at ~72 C zone temperature), while mode C (`sconfig 10`) held configured floors/ceilings. Those results led to the old B-vs-C distinction, which v0.2.7 supersedes because TGAME’s rapid thermal steps caused visible stutter during Dec 27 testing (see below).
- Historical v0.2.4–v0.2.6 note: `gpu_working_opp_table` has 6 OPPs (950/880/800/610/430/350 MHz). Those builds locked `fix_target_opp_index` with an index from that table; live evidence and ESK source later showed `fix_target_opp_index` actually indexes the STACK OPP table (852 MHz down to 219 MHz), so those locks were not at the intended frequency. v0.2.7 uses `stack_working_opp_table` instead.
- Backlight is `/sys/class/leds/lcd-backlight/brightness` with `max_brightness=4095`. Brightness helper only lowers brightness when above the configured cap.
- Charger nodes: `/sys/class/power_supply/mtk-master-charger/constant_charge_current_max` (microamp units; 500000 observed) and `/sys/class/power_supply/usb/input_suspend` (root-writable pause switch). Charge helper only lowers current when above the configured cap; pause fallback uses `usb/input_suspend=1`.
- `cmd activity get-foreground-activity` is unsupported on this ROM; the `dumpsys activity activities` fallback correctly returned `com.android.launcher3` and `com.pubg.imobile`.
- `com.pubg.imobile` (BGMI) is installed and auto-discovered along with the known PUBG package list.
- Foreground watcher test (v0.2.x historical): launching BGMI applied mode B (`sconfig 9`, CPU bounds, GPU index as selected by the old table, schedutil), and pressing Home restored the stock snapshot. The initial v0.1.x restore wrote `sconfig -1` back; later testing proved `-1` leaves `mi_thermald` on the last game profile, so v0.2.4 restores `0` instead. Mode C applied `sconfig 10` and restores `0`. v0.2.7 changes Mode B to `sconfig 10` as well, with lower CPU/GPU targets than C and the heat guard.
- Snapshot restore verified exact for CPU min/max, schedutil limits, GPU OPP lock, and I/O tweaks. Helper brightness/charge correctly skipped writes when the current value was already below the cap.
- After CoolWing removal, `/proc/mounts` had no `CWgsm` overlays and stock xaga thermal files/vendor modules were in use.

## v0.2.0 automation live validation (isolated temp state)

Validated the new engine from `/data/local/tmp/hyperwing-v020` with `HYPERWING_STATE=/data/local/tmp/hw-v020-state` while the installed v0.1.0 watcher was paused:

- Fresh state probed all expected nodes, defaulted `strict_hold=auto`, `screen_off_restore=1`, and `game_mode_*=default`, and read `screen_on=1` from `dumpsys power`.
- Historical v0.2.0 validation: manual Mode B apply set `sconfig=9`, CPU floors/ceilings and the old GPU table index for 85%; `apply normal` restored exact stock values and removed the snapshot. Current v0.2.7 Mode B uses `sconfig=10` and GPU stack index 10 for 85% (BGMI 90% → stack index 8).
- With selected mode B and `game_mode_bgmi=C`, launching BGMI automatically applied `active_mode=C`, `profile=bgmi`, `sconfig=10`, CPU floors 1.1/1.6/1.6 GHz with full 2.0/2.85/2.85 GHz ceilings, and GPU OPP index 0.
- Drifting `sconfig` to `0`, freeing the GPU, and lowering CPU bounds while BGMI was in the foreground: `strict_hold=auto` re-asserted `sconfig=10`, GPU index 0, and Mode C CPU bounds without duplicating the snapshot entry.
- Pressing Home restored normal mode (GPU free, snapshot removed) and stopped cleanly. The saved boot value `sconfig=-1` is normalized to `0` on restore in v0.2.4.
- Noted that the vendor thermal service may still clamp CPU bounds dynamically under heat; strict hold corrects target drift on the next watcher tick.

## Mode C live BGMI session findings (2026-12-25)

- Mode C ran BGMI for about 25.7 minutes (`sconfig=10`, NOLIMITS) and restored normal at 21:23:48. The vendor thermal dump switched from `NOLIMITS` to `NORMAL` at 21:23:47, consistent with the game exit / HyperWing restore transition rather than an emergency shutdown. Android reported Thermal Status 0 and no thermal warning event was found in logcat.
- The framework/vendor repeatedly reset CPU `scaling_min_freq` to hardware minimum (`450000` on policy0, `200000` on policy4) every few seconds. v0.2.4 strict hold corrected this about 170 times; v0.2.5 writes only the drifted node and throttles logging.
- Thermal load during Mode C: virtual sensor 40.6 °C at apply → 49.88 °C at exit, battery 48.6 °C, `mtktsAP` 60.6 °C, battery level 3 %. NOLIMITS still enforces its vendor temperature thresholds (around 50/51 °C `temp_state`) and never disables battery/charging protection.
- After gaming, charging the near-empty battery at ~42.6 °C triggered the kernel battery thermal step (`thermal_level 12 → 10`) and the brightness cooler (`brightness0-clone` state 70). This is stock battery/charging safety behavior and cannot safely be disabled.

## Vendor thermal config mapping (decoded 2026-12-27)

Parsed from `/data/vendor/thermal/decrypt.txt` on xaga:

| `sconfig` | Vendor config | Key behavior |
| --- | --- | --- |
| `0` | `thermal-normal.conf` | CPU4 steps start ~35 °C; CPU5–7 hotplug at 49 °C; GPU `MONITOR-GPU` targets 10/20/39 at 43/45/48 °C. |
| `9` / `13` / `16` | `thermal-tgame.conf` | Aggressive game steps: CPU0 44 °C→1.7 GHz, 46 °C→1.3 GHz, 48 °C→800 MHz; CPU4/7 44 °C→2.35 GHz through 45/45.7/46.5/47.2/48 °C steps down to 800 MHz; GPU target 20 at 46 °C, 39 at 48 °C; CPU6+7 hotplug at 49 °C. |
| `10` | `thermal-nolimits.conf` | CPU thresholds start at VS 51 °C (CPU0/4 → 500→200 MHz steps, CPU7 → 1.3 GHz); `TEMP_STATE` at 50/51 °C; battery/BCL/HBM/backlight monitors active; GPU `MONITOR-GPU` trig 15000 target 5, which sets `THERMAL_AP` ceiling 39 (lowest STACK OPP, 219 MHz) when active. |
| `20` | `thermal-mgame.conf` | CPU4/7 cap from 42 °C (2.35 GHz) down to 800 MHz at 46 °C; more aggressive than TGAME. |
| `30` | `thermal-per-normal.conf` | Performance/normal variant. |
| `500` / `520` | `thermal-hp-normal.conf` / `thermal-hp-mgame.conf` | High-performance variants. |

Important consequence: NOLIMITS (`10`) does not simply mean unlimited. Its CPU throttling cliff is very steep at ~51 °C, and its GPU thermal monitor can pin `THERMAL_AP` to the lowest stack OPP (219 MHz). Because a fixed `fix_target_opp_index` value bypasses `THERMAL_AP`, HyperWing’s v0.2.7 heat guard releases both the fixed GPU lock and `sconfig=10` when VS/battery get hot so vendor/hardware protection is not bypassed while hot.

## Dec 27 v0.2.6 session findings and v0.2.7 response

Both Dec 27 sessions were run while charging, which adds heat and confounds thermal comparisons.

- **Mode C (`sconfig=10`, NOLIMITS) session:** VS rose 35.8 → 47.9 °C, battery 36.3 → 46.9 °C, `mtktsAP` 40.8 → 58.9 °C, `charger_therm` reached 51.8 °C. NOLIMITS CPU thermal steps / `TEMP_STATE` did not trigger in the captured log, yet strict hold re-asserted drifted CPU minimum frequencies every 2–4 s in bursts (6–24 writes/3–11 events per minute). At 11:09:31 VS 46.1 °C, brightness 160 → 401. Lag onset after ~9–11 min was not conclusively proven because the relevant logs were overwritten and GPU frequency/FPS were not logged; likely contributors were combined heat/charging, fixed GPU power, strict-hold re-write churn against OS thermal changes, and NOLIMITS’ 51 °C cliff / broken GPU ceiling.
- **Mode B (`sconfig=9`, TGAME) session:** BGMI ran with the old (wrong) fixed GPU index 1, CPU0 min 800 MHz, CPU4/7 min 1.2 GHz. TGAME logged CPU0 at 1.7 GHz at 11:34:05 and CPU4/7 oscillating 2.05 ↔ 2.35 GHz every 1–2 s around 45 °C from 11:37:18 (28 entries), matching the user-visible stutter.
- A short 6-process stress test with `sconfig=10` showed `is_cpu_limit=1` around VS 42 °C even though `temp_state=0` and `cpu_limits` were empty; the hidden limiter (possibly FPSGO or another kernel thermal path) is not fully understood. v0.2.7 telemetry logs `is_cpu_limit`/`is_gpu_limit` and limits so future sessions can capture it.

v0.2.7 changes responding to these findings:

1. Mode B uses `sconfig=10` with CPU floor 35% / max 100% and GPU 85% (BGMI 90% → stack index 8), while Mode C uses CPU floor 55% / max 100% and GPU 100% (stack index 0). This avoids TGAME’s 44–48 °C oscillation.
2. GPU lock uses `stack_working_opp_table` so 85/90/100% select actual stack frequencies (721/773/852 MHz on the observed table).
3. `strict_hold=auto` covers both B and C; a heat guard enters at VS ≥ 49 °C or battery ≥ 46 °C, restores stock CPU bounds and frees the GPU lock, writes vendor normal `sconfig=0`, pauses strict hold, and resumes only after VS ≤ 47 °C and battery ≤ 44 °C. It logs entry/clear and re-applies the expected gaming `sconfig` on resume without changing the saved snapshot.
4. Periodic telemetry (~30 s) plus apply/exit logs capture VS/battery/mtktsAP/charger temperatures, capacity/status/current, cooling device states, CPU min/current/max, GPU fixed/current stack frequency, `gpu_info`, `THERMAL_AP` ceiling, `is_cpu_limit`/`is_gpu_limit`, `sconfig`, strict-hold and guard state.

## HYPER AI analysis

See `docs/hyper-ai-comparison.md` for the archive analysis, compatibility findings on xaga, mechanisms adopted into HyperWing, and risky mechanisms deliberately left out.

## WebUI responsiveness (v0.2.9)

The WebUI/freeze investigation found two main causes of lag while changing options and scrolling to the activity log:

- **Engine overhead:** every 5-second `ui-state` poll and every watcher tick ran `dumpsys power` (hundreds of milliseconds of binder work), and `ui-state` spawned ~70 `awk` processes plus `grep`/`sed`/`head`/`cat`/`tr` chains. Each setting change ran `config set` followed by a separate `ui-state` call. The watcher also spawned `dumpsys` plus foreground/package parsing pipelines every tick. v0.2.9 replaces these with a backlight sysfs screen-state fast path (with `dumpsys` fallback), a revision-backed in-shell config cache, and builtin-only state/probe/node/foreground parsing. Screen-off restore skips the backlight write while the panel is off so restoring stock cannot flip the backlight node back above 0 and look like a wake-up.
- **WebUI layout/paint:** the log box wrapped very long telemetry lines inside a fixed-width area, the page used a fixed background gradient, the modal used `backdrop-filter: blur()`, and cards/mode cards had large shadows with an opacity transition while busy. v0.2.9 changes the log box to `white-space: pre` horizontal scroll with contained overscroll and removes/reduces those paint-heavy effects. State rendering and log updates are skipped when nothing changed, package chips are cached, and polling/saves are serialized and paused when hidden.

The offline simulator tests cover the sysfs screen-state path, `ui-state` not invoking `dumpsys`, and the screen-off backlight restore behavior.

### On-device confirmation (v0.2.10)

Initial v0.2.9 device testing exposed two remaining issues: the probe cache check used `:-` and treated an empty `PROBE_ROOT` on a real root shell as unset, re-running the full probe on every `ui-state`; and Android `mksh` implements `printf` as an external `/system/bin/printf`, so dozens of state lines spawned dozens of processes. v0.2.10 fixes the probe comparison, uses mksh's builtin `print` for hot-path output (POSIX `printf` fallback for offline tests), and resolves module paths and the existing state directory without `dirname`/`pwd`/`mkdir`/`chmod` forks.

Measured on xagain (Magisk/KernelSU root shell, Android 17, ESK Reborn 0.3.3):

- `hyperwing ui-state`: ~0.02–0.05 s per call (v0.2.9 was ~2.73 s; v0.2.8 used `dumpsys` plus ~70 `awk` forks).
- `hyperwing config set notify 1`: ~0.13 s.
- Screen state fast path: backlight brightness `32` → `screen_on=1`; `input keyevent KEYCODE_POWER` → brightness `0`, `screen_on=0`; wake → brightness `626`, `screen_on=1`. No `dumpsys` was needed.
- Probe cache persisted as `PROBE_VERSION='v0.2.10'` and did not re-probe on subsequent `ui-state` calls.

## Dec 27 evening heat-guard sessions and v0.2.11 Mode C response

Two BGMI sessions were captured after the user reported "okay at first, then full of frame drops":

- **Mode B (16:59–17:15, unplugged):** started at VS 38 °C / battery 38 °C, GPU fixed at stack index 8 (773 MHz). At 17:07:59 the heat guard fired on battery 46 °C, released the GPU lock (`gpu_cur=219000`), restored stock CPU bounds, and wrote `sconfig=0`. It cleared at 17:11:36, re-triggered at 17:14:09 on battery 46 °C, and stayed active until exit.
- **Mode C (17:17–17:32, unplugged):** started warm at battery 43 °C, GPU fixed at stack index 0 (852 MHz). At 17:20:18 battery 46 °C fired the heat guard (GPU 219 MHz); it cleared at 17:24:53, re-triggered at 17:27:28, and cleared at 17:31:34 near exit.

The repeated drop to 219 MHz was the heat guard, not random throttling. The user asked for Mode C to behave exactly like CoolWing. Re-inspection of `Cool6Wing.zip` showed its effective xaga change is replacing `/system/vendor/bin/mi_thermald` with a 51-byte comment stub, so `mi_thermald` never runs; CoolWing has no userspace heat guard and none of its xaga-inapplicable Qualcomm/OPPO files are active. Its installer also contains ad/Telegram redirect links, and HyperWing still does not include or execute any CoolWing files.

v0.2.11 therefore makes Mode C CoolWing-style using native shell controls:

- On Mode C game apply, `stop mi_thermald` is run and `$STATE/vendor_thermald_paused` is written; `sconfig=10`, CPU floors/ceilings, GPU stack OPP lock, and strict hold are then applied.
- `guard_check_locked` returns immediately for Mode C, so VS/battery temperatures do not trigger the heat guard or release boost.
- Normal restore (game exit, screen-off restore, watcher stop, disable, config reset) writes the saved stock snapshot, then runs `start mi_thermald` and clears the marker.
- Mode B keeps the existing heat guard. Kernel, hardware, and emergency battery protection are untouched.

### Live validation (v0.2.11 on xagain)

- Installed v0.2.11 with watcher stopped, then started the watcher: status showed `Heat guard: off    Vendor heat service: active`, `mi_thermald` running, marker absent.
- Manual Mode C apply (while charging at 32%, VS 38 °C / battery 38 °C):
  - `init.svc.mi_thermald=stopped`, `$STATE/vendor_thermald_paused` present.
  - `sconfig=10`, GPU fixed at stack index 0 (`852 MHz`), CPU floors policy0 1.1 GHz / policy4 1.6 GHz.
  - `ui-state` reported `active=game`, `active_mode=C`, `guard=off`, `vendor_thermal=paused`; telemetry included `vendor_thermal=paused`.
- `apply normal`: `mi_thermald` running again, marker absent, `sconfig=0`, GPU free (`-1`), `ui-state` reported `active=normal`, `vendor_thermal=active`.
- Observed while charging: CPU `scaling_max_freq` was repeatedly clamped to policy0 1.4 GHz / policy4 2.35 GHz / policy7 2.2 GHz and strict hold corrected it. Restarting `mi_thermald` manually with `sconfig=10` did not stop the clamp, so it is not caused by pausing `mi_thermald`; likely a charging/kernel-side limiter to investigate separately if it persists on unplugged sessions.

## History and boundaries

- CoolWing v6 (`CWgsm`) was inspected and found unsafe to flash as-is (Qualcomm/OPPO hard-coded paths, third-party scripts, ad/promotion links, unsafe stubs). HyperWing does not include or execute any of its files. v0.2.11 reproduces only its effective xaga mechanism (paused `mi_thermald` + no userspace heat guard) for Mode C via dynamic `stop`/`start` of the existing service, with automatic restore.
- OctWing and GamWing were inspected for ideas only; HyperWing does not include their unsafe panic/log/fsync/SQLite or Qualcomm tweaks.
- HYPER AI (Chozen ROM) was inspected for automation ideas only; HyperWing does not include its binaries, ROM gate, thermal-service overrides, bundled APK, CDN WebUI, or destructive behaviors.
- `themes`/charging/GPU behavior is conservative: only nodes that exist and are writable are touched, always snapshotted first.
