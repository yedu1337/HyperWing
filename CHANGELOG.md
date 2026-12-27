# Changelog

## v0.2.14

### Fixed

- The installer now flushes module files to disk with `sync` after installation. On filesystems using `f2fs` with `fsync_mode=nobarrier`, rebooting immediately after a root-manager update could leave installed files with valid sizes but zero-filled contents (missing WebUI, empty `module.prop`, watcher not starting).

## v0.2.13

### Changed

- Polished documentation links and wording for a cleaner standalone presentation. No functional changes from v0.2.12.

## v0.2.12

### Changed

- Cleaned UI, comments, and documentation wording for a fully standalone HyperWing presentation. No functional changes from v0.2.11.

## v0.2.11

### Changed

- Mode C — Extreme now pauses the vendor thermal service and skips the heat guard while a game is active:
  - HyperWing pauses the vendor userspace thermal service (`mi_thermald`) when Mode C starts and starts it again when gaming mode ends, when the screen turns off (if screen-off restore is on), when the watcher stops, or on normal restore.
  - The userspace heat guard is skipped in Mode C, so it no longer drops the GPU lock to 219 MHz / `sconfig=0` when the battery reaches 46 °C. CPU/GPU targets and strict hold stay active for the whole session.
  - Kernel, hardware, and emergency battery protection are still left in place; HyperWing does not disable hardware shutdown or charging safety limits.
- Mode B — Relaxed Gaming keeps the existing heat guard (enter at ~49 °C VS / 46 °C battery, clear at ~47 °C VS / 44 °C battery).
- `status`, `ui-state`, telemetry, and the WebUI Technical details now show whether the vendor heat service is active or paused. Mode C warnings and docs explain the reduced software heat protection clearly.

### Verified

- Offline simulation tests cover Mode C pausing/restarting `mi_thermald`, skipping the heat guard at 52 °C VS / 48 °C battery while keeping `sconfig=10`, GPU index 0, and CPU floors, switching Mode C back to Mode B, and Mode B heat-guard behavior remaining unchanged.

## v0.2.10

### Fixed

- Fixed the v0.2.9 probe cache check treating an empty `PROBE_ROOT` (the normal value on a real root shell) as unset, which re-ran the full device probe on every `ui-state` refresh. With this fix, `ui-state` dropped from about 2.7 seconds to roughly 20–50 ms on the Redmi K50i (xagain) test device.
- Removed the remaining expensive external process spawns from the hot path on Android:
  - Android's `mksh` has no `printf` builtin, so the engine now uses the builtin `print` (with a POSIX `printf` fallback for tests) for state lines, config values, node reads, mode lookups, guard/telemetry readers, and state writes instead of spawning `/system/bin/printf` dozens of times per refresh.
  - Module path resolution no longer spawns `dirname`/`pwd` on every invocation, and the state directory check no longer runs `mkdir`/`chmod` when the directory already exists.

### Verified on device

- `hyperwing ui-state` measured about 0.02–0.05 s on xagain (previously about 2.73 s in v0.2.9).
- `config set` measured about 0.13 s.
- Screen-off/on fast path confirmed on xagain: backlight node `32` → `screen_on=1`, screen off `0` → `screen_on=0`, screen on `626` → `screen_on=1`, with no `dumpsys` call in `ui-state`.

## v0.2.9

### Fixed

- Made the WebUI and its state refresh much faster, especially while scrolling to the activity log:
  - The engine no longer runs `dumpsys power` on every `ui-state` poll or watcher tick. Screen on/off is read directly from the panel backlight node (0 = off, above 0 = on), with `dumpsys power` kept only as a fallback when the node is missing or unreadable.
  - Screen-off restore no longer writes the saved brightness back to the backlight node while the panel is off, so restoring normal mode cannot make the screen look awake and immediately re-enable gaming mode.
  - Configuration is loaded once into shell variables and reloaded only when settings change, instead of spawning two `awk` processes (plus command substitutions) for every key on every refresh.
  - `ui-state`, mode label lookup, probe validation, boot-id checks, node reads, foreground package parsing, game detection, and watcher state reads now use shell builtins instead of dozens of `cat`/`awk`/`grep`/`sed`/`tr` processes per refresh or tick. The watcher also avoids rewriting the foreground state file when the package has not changed.
  - The WebUI skips re-rendering when the state text is unchanged, rebuilds package chips only when the package lists change, prevents overlapping polls or setting saves, refreshes only while visible, and only rewrites the log box when the log text changed. The log fetch is reduced to 60 lines.
  - The log box now uses horizontal scrolling (`white-space: pre`) with contained overscroll instead of wrapping long telemetry lines, and the fixed page background gradient, modal backdrop blur, large shadows, and busy-state opacity transition were removed or reduced to keep scrolling smooth.

### Changed

- Offline simulation tests now verify that `ui-state` does not call `dumpsys` when the backlight node is available, that screen on/off is detected from the backlight value, and that screen-off restore leaves the backlight node at 0.

## v0.2.8

### Fixed

- Refresh the cached device probe (`device.env`) automatically when the module version changes. Upgrading from v0.2.6 or earlier could keep an old `device.env` without the new `GPU_STACK_TABLE`, `GPU_STATUS`, `BATTERY_CURRENT`, `BOARD_TEMP`, or kernel-limit paths, causing v0.2.7 GPU selection and telemetry to miss the new nodes until a manual rescan. The probe now includes the module version and refreshes itself after upgrades.

## v0.2.7

### Fixed

- Fixed GPU speed lock selection on MT6895: `fix_target_opp_index` fixes a **STACK OPP** index, not an index into the 6-entry `gpu_working_opp_table`. HyperWing now selects from `stack_working_opp_table`, so Mode B/90% picks stack index 8 (~773 MHz), Mode B/85% picks index 10 (~721 MHz), and Mode C/100% picks index 0 (852 MHz). Restore still writes back the exact original state (`-1` or fixed index).
- Moved Mode B from vendor TGAME (`sconfig=9`) to the relaxed `sconfig=10` policy with a lower CPU floor and GPU target than Mode C. On xaga, TGAME’s 44–48 °C CPU/GPU throttling steps and CPU6/7 hotplug were causing rapid 2.05↔2.35 GHz oscillation and stutter; NOLIMITS also has a severe 51 °C CPU cliff, so the new heat guard handles hot conditions explicitly.
- Fixed `strict_hold=auto` to cover both Relaxed Gaming (B) and Extreme (C), instead of Mode C only.

### Added

- Heat guard for Modes B and C: when virtual-sensor temperature reaches ~49 °C or battery temperature reaches ~46 °C, HyperWing releases forced CPU/GPU limits back to their saved stock values, writes vendor normal `sconfig=0`, and pauses strict hold so vendor and hardware heat control can act. It resumes boost only after cooling to ~47 °C VS and ~44 °C battery (hysteresis), logs entry/clear events, and restores the expected gaming `sconfig` on resume. The stock snapshot is preserved for normal exit restore.
- Compact periodic telemetry (every ~30 s while gaming, plus on apply/exit): VS/battery/mtktsAP/charger temperatures, capacity/status/current, `is_cpu_limit`/`is_gpu_limit`, per-cluster CPU min/current/max, GPU fixed index/current stack frequency/`gpu_info`/`THERMAL_AP` ceiling, active cooling states, `sconfig`, strict-hold mode, and guard state. Missing nodes are handled safely, and existing log rotation bounds growth.
- Diagnostics `Heat guard` status in the WebUI and CLI status output.

### Changed

- WebUI, README, and device notes now explain honestly that both B and C use the relaxed vendor heat policy, how the heat guard works, how GPU stack OPP locks bypass vendor `THERMAL_AP` ceilings while held, and why charging during long sessions adds heat.
- Offline simulation tests now cover the stack OPP table, Mode B `sconfig=10`, BGMI/PUBGM GPU stack indices, B/C automatic strict hold, heat-guard entry/hysteresis/resume with sconfig and GPU/CPU release, and telemetry fields.

## v0.2.6

### Fixed

- Verify the thermal `sconfig` read-back after restoring the normal profile; if the write is rejected or does not stick, the restore is reported as failed and the snapshot is kept for retry.

## v0.2.5

### Changed

- Strict hold now rewrites only CPU frequency limits that actually drifted and logs a throttled summary (first correction, then at most once per minute, plus a session summary) instead of writing both bounds every few seconds and filling the log with repeated lines.
- CPU, schedutil, and GPU nodes are recorded in the stock snapshot at apply time even when their values already match the target, so a later strict-hold correction can never capture a drifted value as the stock value.
- Documented the Mode C BGMI session findings: vendor and framework resets of CPU minimum frequencies, the normal return of the thermal profile when gaming ended, and the separate battery/charging thermal protection that remains active.

## v0.2.4

### Fixed

- Restore the vendor normal thermal profile (`sconfig=0`) after gaming instead of writing the boot default `-1`, which this ROM's thermal service ignores and which could leave the last game thermal profile active after exit or reboot.
- Added an offline simulation test covering a boot-time `sconfig=-1` snapshot and normal-profile restore.

### Changed

- Clarified that Extreme mode still leaves battery, charging, brightness, and emergency safety limits active; it relaxes CPU/GPU limits but cannot disable hardware thermal protection.

## v0.2.3

### Changed

- Restored module author branding to `HyperWing`.

## v0.2.2

### Changed

- Updated module author branding.

## v0.2.1

### Changed

- Rewrote WebUI option names and descriptions in plain language so each control is easy to understand without technical knowledge.
- Renamed the WebUI sections to Performance mode, Automatic game switching, Automatic behavior, Optional helpers, and Technical details.
- Added plain-language explanations for each item in Technical details, including the heat-control file, heat policy value, GPU speed lock, screen state, battery, kernel, and settings folder.
- Replaced raw configuration-key notifications with friendly setting names.
- Clarified safety and heat warnings for Extreme mode and per-game Extreme overrides.
- Updated mode descriptions for consistency between the WebUI and CLI.

## v0.2.0

### Added

- Optional strict profile hold (`strict_hold=auto|1|0`) that re-asserts CPU bounds, GPU lock, and schedutil tuning without disturbing the stock snapshot. `auto` holds Mode C only.
- Per-game thermal-mode overrides (`game_mode_bgmi`, `game_mode_pubgm`, `game_mode_newstate`) with automatic switching in the watcher and confirmation for Extreme mode in the WebUI.
- Screen-off restore (`screen_off_restore=1`) that returns stock values when the screen turns off during a game and re-applies gaming mode when the screen returns.
- Automatic re-apply when configuration changes while a game is active.
- In-app module update support through `updateJson` and GitHub Releases.
- Release automation and update metadata.

### Changed

- Refreshed module and WebUI copy for a cleaner standalone presentation.
- Mode descriptions now explain how each profile behaves with the device thermal service.
- Diagnostics now include screen state.
- Expanded offline simulation tests to cover overrides, strict hold, and screen-off behavior.

### Fixed

- Case-insensitive per-game override normalization.
- Avoided duplicate GPU logging during strict hold ticks.
- Normalized discovered package lists reliably.

## v0.1.0-dev

- Initial xaga/MT6895 shell engine, WebUI, modes A/B/C, snapshot/restore, helpers, and PUBG variant watcher.
