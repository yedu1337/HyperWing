# HyperWing

[![Latest release](https://img.shields.io/github/v/release/yedu1337/HyperWing?style=flat-square&color=0ea5e9)](https://github.com/yedu1337/HyperWing/releases/latest)
[![CI](https://img.shields.io/github/actions/workflow/status/yedu1337/HyperWing/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/yedu1337/HyperWing/actions/workflows/ci.yml)
[![License](https://img.shields.io/github/license/yedu1337/HyperWing?style=flat-square)](LICENSE)
[![Device](https://img.shields.io/badge/device-Redmi%20K50i%20(xaga)-1e3a5f?style=flat-square)](#requirements)

Adaptive gaming and thermal engine for the **Redmi K50i** (`xaga` / `xagain`, model `22041216I`, MediaTek MT6895).

Set it once. HyperWing watches for any PUBG Mobile variant, applies the right gaming profile automatically while it is in the foreground, and restores your stock values when you leave. It uses runtime node discovery, per-boot snapshots, a local WebUI, and a shell CLI.

## Contents

- [Requirements](#requirements)
- [Installation](#installation)
- [Quick start](#quick-start)
- [Updating from BakaSU or another root manager](#updating-from-bakasu-or-another-root-manager)
- [Features](#features)
- [Modes](#modes)
- [Automation](#automation)
- [Game detection](#game-detection)
- [Helpers](#helpers)
- [WebUI](#webui)
- [CLI](#cli)
- [Configuration keys](#configuration-keys)
- [Runtime state and restore](#runtime-state-and-restore)
- [Building and releasing](#building-and-releasing)
- [Project layout](#project-layout)
- [Testing](#testing)
- [Troubleshooting](#troubleshooting)
- [Uninstall and rollback](#uninstall-and-rollback)
- [Documentation](#documentation)

## Requirements

- **Device:** Redmi K50i (`xaga` / `xagain`, model `22041216I`, MT6895).
- **Root manager:** BakaSU, KernelSU/Next, APatch, MMRL-compatible WebUI host, or Magisk-compatible installer.
- **Runtime:** Android with standard sysfs/procfs and root shell access. HyperWing probes every node at runtime; missing nodes are skipped and logged.
- **WebUI:** Open HyperWing from your root manager's module page to use the local control panel. Terminal access is optional.

HyperWing uses a shell engine and local WebUI with no `/system` mounts, no bundled native binaries, and automatic snapshot/restore for every touched node.

## Installation

1. Download the latest `HyperWing-vX.Y.Z.zip` from [Releases](https://github.com/yedu1337/HyperWing/releases/latest).
2. Open **BakaSU / KernelSU / APatch / Magisk** → **Modules** → install the ZIP from storage.
3. Reboot the device.
4. Open the module's **WebUI** or run the CLI as root.

Default settings work immediately: selected mode **B – Relaxed Gaming**, auto game detection on, strict hold `auto`, screen-off restore on, and per-game overrides set to `default`.

## Quick start

1. Open **BakaSU / KernelSU / ReSukiSU / APatch → Modules → HyperWing → WebUI**.
2. Keep the main switch **ON**.
3. Choose a **Performance mode**:
   - **A — Stock+** for normal heat limits with faster CPU response.
   - **B — Relaxed Gaming** for balanced gaming (recommended default).
   - **C — Extreme** for maximum performance with reduced heat protection (use a cooler).
4. Leave automatic behavior and helpers at their defaults for the first run.
5. Open a supported PUBG game. Wait a few seconds — HyperWing applies the effective mode automatically.
6. Leave the game or press Home. HyperWing restores the saved stock values automatically.

### Main controls

| Control | What it does |
| --- | --- |
| **Start gaming mode now** | Applies the selected gaming mode immediately. Manual mode pauses automatic switching until you tap Back to normal. |
| **Back to normal** | Restores stock settings and resumes automatic game detection. |
| **Refresh game detection** | Re-probes device nodes and rescans installed game packages. |
| **Refresh** | Reloads the WebUI state and activity log. |

### What happens during a game

- When a supported game is in front and the screen is on, HyperWing waits one watcher tick (about 2 seconds), saves the current stock values once, and applies the effective mode and enabled helpers.
- When you leave the game, it waits two watcher ticks (about 4 seconds) and writes the saved stock values back.
- If the screen turns off during a game, stock values return quietly and gaming mode resumes when the screen turns on and the game is in front again.
- Changing the selected mode, a per-game override, or a helper setting while a game is active re-applies the effective profile immediately.
- Every touched node is restored when the game exits, manual mode is stopped, the watcher stops, the module is removed, or the device reboots.

## Updating from BakaSU or another root manager

HyperWing includes `updateJson` in `module.prop`:

```text
updateJson=https://raw.githubusercontent.com/yedu1337/HyperWing/main/update.json
```

The root manager reads `update.json` from the `main` branch, checks the published release, and can install the new module ZIP directly:

- **BakaSU / KernelSU-compatible managers:** open **Modules** → tap **HyperWing** → use the update control when a new version is announced.
- **Manual update:** download the new ZIP from [Releases](https://github.com/yedu1337/HyperWing/releases/latest) and install it over the module. User settings in `/data/adb/hyperwing/user.conf` are preserved.
- **After updating:** reboot when the manager prompts so the new engine and watcher start cleanly.

Published releases are built and attached automatically by [`.github/workflows/release.yml`](.github/workflows/release.yml).

## Features

- **Automatic PUBG variant detection** — watches foreground activity and switches gaming/normal profiles by itself.
- **Three performance modes** — Stock+, Relaxed Gaming, and Extreme, with an explicit heat-risk confirmation for Extreme.
- **Per-game mode choices** — each supported game profile can automatically use its own mode.
- **Keep game boost steady** (`strict_hold`) — stops heat control from lowering the gaming settings while you play. Defaults to **Automatic** so Relaxed Gaming and Extreme are kept steady. Relaxed Gaming keeps a heat guard that pauses boost and returns the vendor normal heat policy if the phone gets hot; Extreme runs CoolWing-style with the vendor thermal service paused while gaming and no heat guard.
- **Screen-off restore** — restores stock when the screen turns off during a game and resumes gaming mode when it returns.
- **Optional in-game helpers** — stable GPU speed, screen brightness cap, charging limit, faster CPU response, storage performance tweaks, and optional notifications.
- **Snapshot and exact restore** — every touched node is recorded once per boot and restored on exit, watcher stop, module removal, or reboot.
- **Plain-language WebUI + CLI** — everyday controls use clear descriptions, while Technical details explains the heat-control file, heat policy value, GPU speed lock, heat guard, vendor heat service, screen state, battery, kernel, settings folder, and activity log.
- **Diagnostics and logs** — device probing, node availability, current snapshot, battery state, compact temperature/limit telemetry, and recent activity are readable from the WebUI or CLI.
- **Direct GitHub updates** — `updateJson` lets BakaSU/KernelSU-compatible managers install new releases directly.
- **Broad root-manager support** — shell-based module with no system mounts and no device-specific binaries.

## Modes

Modes live in [`config/profiles.conf`](config/profiles.conf); percentages are relative to each CPU cluster's own `cpuinfo_max_freq`. Per-game tightening overrides live in [`config/game_profiles/`](config/game_profiles).

| Mode | `sconfig` | CPU bounds | GPU target | Behavior |
| --- | --- | --- | --- | --- |
| **A — Stock+** | unchanged | stock | stock | Keeps the stock thermal policy, CPU bounds, and GPU policy; applies responsive schedutil tuning and optional helpers. |
| **B — Relaxed Gaming** | `10` (fallback `13 16`) | floor 35%, max 100% | 85% (BGMI 90%) | Moderate gaming boost using the relaxed vendor heat policy with lower CPU/GPU targets than Extreme. Boost pauses automatically if the phone gets too hot. Recommended default. |
| **C — Extreme** | `10` (fallback `13 9`) | floor 55%, max 100% | 100% | **Warning:** CoolWing-style maximum performance. While a game is active HyperWing pauses the vendor thermal service (`mi_thermald`) and skips the heat guard, then restarts the service on exit. High heat, battery wear, stuttering, or shutdown risk. Use a cooler. Requires confirmation in the WebUI. |

If a `sconfig` value is rejected, HyperWing tries the configured fallback values in order and logs the result.

### Choosing a mode

- Use **A — Stock+** when you want normal thermal protection and no extra heat risk.
- Use **B — Relaxed Gaming** for daily BGMI/PUBG sessions. Modes B and C both use the relaxed vendor `sconfig=10` policy (on xaga this avoids the aggressive 44–48 °C TGAME throttling steps), so B keeps lower CPU floors and a lower GPU target than C rather than relying on the vendor game profile to limit power. The built-in heat guard pauses boost if the phone gets hot.
- Use **C — Extreme** only with active cooling or if you specifically accept CoolWing-style behavior. It raises CPU/GPU targets for maximum sustained performance, pauses the vendor userspace thermal service (`mi_thermald`) while a game is active, skips the heat guard, and restarts `mi_thermald` when gaming ends. It carries heat, battery wear, stuttering, and shutdown risk. Kernel, hardware, and emergency battery protection cannot be disabled safely and remain in place.
- **Mode B heat guard:** at roughly 49 °C virtual-sensor (VS) or 46 °C battery temperature it releases the forced CPU/GPU settings, writes the vendor normal heat policy (`sconfig=0`), and pauses strict hold. It resumes game boost only after the phone cools to roughly 47 °C VS and 44 °C battery. This is a safety pause for forced boost, not a replacement for hardware or battery protection. Mode C does **not** run this guard.
- Use **Keep game boost steady → Automatic** (default) to keep Mode B and Mode C steady. Use **Always on** to include Mode A; **Off** disables strict hold (the Mode B heat guard still runs).
- Charging while gaming adds heat. Prefer playing without charging, or enable **Limit charging while gaming**, and use a cooler for long Mode C sessions.

## Automation

All automation is set-once. The watcher reads the current settings each tick, and changes made from the WebUI/CLI while a game is active are re-applied immediately.

| Setting | Default | What it does |
| --- | --- | --- |
| `thermal_mode` | `B` | Selected mode used by games without a per-game override. |
| `game_mode_bgmi` / `game_mode_pubgm` / `game_mode_newstate` | `default` | `A`, `B`, `C`, or `default` (follow selected mode). Applied automatically when that profile is in front. |
| `strict_hold` | `auto` | `auto` holds CPU bounds, GPU lock, and schedutil tuning for Modes B and C; `1` holds every mode; `0` disables hold. The Mode B heat guard pauses hold when hot; Mode C has no heat guard and pauses the vendor thermal service instead. Corrections never replace the stock snapshot. |
| `screen_off_restore` | `1` | Restores stock quietly when the screen turns off during a game and re-applies gaming mode when it returns. |
| `reassert` | `1` | Corrects `sconfig` drift while gaming. |
| `auto_detect` | `1` | Enables automatic foreground game switching. |
| `auto_discover` | `1` | Discovers installed PUBG/BGMI/Battlegrounds packages dynamically. |
| `debounce_enter` / `debounce_exit` | `1` / `2` | Number of watcher ticks required to enter/exit gaming mode. |
| `watch_interval` | `2` | Watcher polling interval in seconds. |

## Game detection

Known profiles in [`config/games.conf`](config/games.conf):

- **BGMI** (`bgmi`): `com.pubg.imobile`
- **PUBG Mobile variants** (`pubgm`): `com.tencent.ig`, `com.pubg.krmobile`, `com.rekoo.pubgm`, `com.vng.pubgmobile`, `com.tencent.iglite`, `com.tencent.tmgp.pubgmhd`, `com.tencent.tmgp.pubgm`
- **PUBG: New State** (`newstate`): `com.pubg.newstate`

With `auto_discover=1`, installed packages matching `pubg|bgmi|battlegrounds|pubgm` are picked up too. Use `extra_packages` to add arbitrary package names and `disabled_packages` to exclude them.

Foreground detection checks `cmd activity get-foreground-activity`, then `dumpsys activity activities`, `dumpsys window`, and `dumpsys activity top`. Manual **Start gaming mode now** pauses automatic switching until **Back to normal**.

## Helpers

- `helper_gpu=1` — locks the closest GPU **STACK OPP** frequency for modes B/C through `/proc/gpufreqv2/fix_target_opp_index`, using `/proc/gpufreqv2/stack_working_opp_table` (falling back to `gpu_working_opp_table` or GPU devfreq only if that table is missing). On xaga this makes 85% / 90% / 100% select stack index 10 (721 MHz) / 8 (773 MHz) / 0 (852 MHz) instead of the old wrong GPU-OPP indices. The original state (`-1` when free-running or the fixed index) is restored exactly. A fixed stack OPP bypasses vendor `THERMAL_AP` GPU ceilings while held. In Mode B the heat guard releases it when the phone gets hot; in Mode C it stays locked while the vendor thermal service is paused.
- `helper_brightness=0` — caps backlight to `brightness_cap_pct` when a supported backlight node with `max_brightness` exists.
- `helper_charge=0` — caps charge current when a current-limit node exists, or pauses charging at `charge_limit_pct` when only a pause node exists.
- `schedutil_tune=1` — applies `schedutil_up_us` / `schedutil_down_us` to cluster schedutil nodes.
- `extra_tweaks=0` — conservative `read_ahead_kb` and `rq_affinity` changes on internal block queues.
- `notify=1` — HyperWing notifications through `cmd notification post`; failures are ignored.

Missing nodes are skipped and logged. A profile with zero writes reports that clearly.

## WebUI

Open the module page from your root manager (BakaSU, KernelSU/Next, APatch, or MMRL host). The WebUI calls the bundled CLI through the host's `ksu.exec` bridge, supporting sync, callback, Promise-returning, and MMRL-compatible bridge styles.

The WebUI uses plain-language labels and explanations for every control:

- **Performance mode** — Stock+, Relaxed Gaming, and Extreme cards with a heat-risk confirmation.
- **Automatic game switching** — automatic switching, finding other PUBG versions, notifications, other apps to treat as games, ignored games, and per-game mode choices.
- **Automatic behavior** — return to normal when the screen turns off and keep game boost steady (Automatic covers Relaxed Gaming and Extreme; Relaxed Gaming uses the heat guard, while Extreme is CoolWing-style with the vendor heat service paused and no heat guard).
- **Optional helpers** — stable GPU speed, lower screen brightness, charging limit, faster CPU response, and storage performance tweaks.
- **Technical details** — read-only troubleshooting information with explanations for the heat-control file, heat policy value, GPU speed lock, heat guard, vendor heat service, screen state, battery, kernel, settings folder, and activity log.
- **Main controls** — master switch, Start gaming mode now, Back to normal, Refresh game detection, and live status.

## CLI

Run as root on device:

```sh
sh /data/adb/modules/hyperwing/bin/hyperwing status
sh /data/adb/modules/hyperwing/bin/hyperwing ui-state
sh /data/adb/modules/hyperwing/bin/hyperwing scan
sh /data/adb/modules/hyperwing/bin/hyperwing config list
sh /data/adb/modules/hyperwing/bin/hyperwing config get thermal_mode
sh /data/adb/modules/hyperwing/bin/hyperwing mode B
sh /data/adb/modules/hyperwing/bin/hyperwing config set thermal_mode B
sh /data/adb/modules/hyperwing/bin/hyperwing config set strict_hold auto
sh /data/adb/modules/hyperwing/bin/hyperwing config set game_mode_bgmi C
sh /data/adb/modules/hyperwing/bin/hyperwing config set screen_off_restore 1
sh /data/adb/modules/hyperwing/bin/hyperwing apply game --manual
sh /data/adb/modules/hyperwing/bin/hyperwing apply normal
sh /data/adb/modules/hyperwing/bin/hyperwing daemon start
sh /data/adb/modules/hyperwing/bin/hyperwing daemon stop
sh /data/adb/modules/hyperwing/bin/hyperwing foreground
sh /data/adb/modules/hyperwing/bin/hyperwing doctor
sh /data/adb/modules/hyperwing/bin/hyperwing log 80
sh /data/adb/modules/hyperwing/bin/hyperwing notify test
sh /data/adb/modules/hyperwing/bin/hyperwing config reset
```

## Configuration keys

Defaults live in [`config/hyperwing.conf`](config/hyperwing.conf). Overrides are saved in `/data/adb/hyperwing/user.conf`.

`enabled`, `thermal_mode`, `auto_detect`, `watch_interval`, `debounce_enter`, `debounce_exit`, `auto_discover`, `extra_packages`, `disabled_packages`, `screen_off_restore`, `strict_hold`, `game_mode_bgmi`, `game_mode_pubgm`, `game_mode_newstate`, `helper_gpu`, `helper_brightness`, `brightness_cap_pct`, `helper_charge`, `charge_limit_pct`, `charge_current_ma`, `extra_tweaks`, `io_read_ahead_kb`, `io_rq_affinity`, `schedutil_tune`, `schedutil_up_us`, `schedutil_down_us`, `notify`, `reassert`, `log_rotate_kb`, `sconfig_b`, `sconfig_b_fallback`, `sconfig_c`, `sconfig_c_fallback`.

## Runtime state and restore

State lives in `/data/adb/hyperwing/` with mode `700`:

- `user.conf` — your overrides
- `device.env` — probed nodes and device metadata (refreshed automatically after module updates)
- `snapshot.tsv` — original values for the active gaming session
- `expected_sconfig` — expected thermal state while gaming
- `hold_guard` — present while the Mode B heat guard has paused game boost for cooling
- `vendor_thermald_paused` — present while Mode C has paused the vendor `mi_thermald` service; cleared when HyperWing restarts it
- `telemetry_ts` — timestamp of the last periodic telemetry line
- `active`, `active_pkg`, `active_mode`, `active_profile`, `manual` — runtime state
- `current_fg`, `watcher.pid`, `hyperwing.log` — watcher and diagnostics

A new `boot_id` clears stale runtime state and snapshots because sysfs resets on reboot. Restore writes `scaling_min_freq` first, then `scaling_max_freq`, then remaining nodes; a failed restore keeps the snapshot and sets `dirty` for retry. On xaga the stock boot value of `thermal_message/sconfig` is `-1`, but writing `-1` does not switch the vendor thermal service out of the last game profile; restore therefore writes `0` (the vendor normal profile) when the saved value is negative.

## Building and releasing

Build a module ZIP locally:

```sh
sh tests/sim_test.sh
zip -r HyperWing-v0.2.11.zip \
  module.prop customize.sh post-fs-data.sh service.sh uninstall.sh action.sh \
  bin config webroot tools README.md CHANGELOG.md LICENSE docs
```

Release workflow:

1. Bump `version` in `module.prop`, increment `versionCode`, and update `CHANGELOG.md`.
2. Commit and push to `main`.
3. Tag and push:

   ```sh
   git tag v0.3.0
   git push origin v0.3.0
   ```

4. The [Release workflow](.github/workflows/release.yml) runs syntax checks and simulation tests, builds `HyperWing-<tag>.zip`, creates the GitHub Release, attaches the ZIP, and updates `update.json` on `main`.
5. Root managers can then detect the new version through `updateJson`.

## Project layout

```text
.
├── action.sh                 # Root-manager action button (opens WebUI/status)
├── bin/hyperwing             # Shell engine, watcher, CLI, config, restore
├── config/
│   ├── games.conf            # Known PUBG profiles and packages
│   ├── game_profiles/        # Per-profile tightening overrides
│   ├── hyperwing.conf        # Default settings
│   └── profiles.conf         # Modes A/B/C definitions
├── customize.sh              # Module installer
├── docs/
│   ├── device-notes.md       # xaga/MT6895 findings and live validation
│   └── hyper-ai-comparison.md
├── post-fs-data.sh           # Early boot state cleanup
├── service.sh                # Starts watcher after boot
├── uninstall.sh              # Stop watcher, restore, clean state
├── update.json               # Module update manifest for root managers
├── webroot/                  # Local WebUI (HTML/CSS/JS)
├── tests/sim_test.sh         # Offline sysfs simulation tests
└── tools/inventory.sh        # Read-only device inventory
```

## Testing

### Offline automated tests (no device changes)

The simulation suite creates a fake sysfs tree and tests mode changes, restore, GPU stack-OPP lock, screen-off behavior, per-game overrides, strict hold, Mode B heat-guard hysteresis, Mode C CoolWing-style vendor-service pause/skip-guard behavior, and telemetry without touching a real device:

```sh
sh tests/sim_test.sh
```

Expected result:

```text
scan ok
ALL SIM TESTS PASSED
```

Syntax and WebUI checks:

```sh
sh -n bin/hyperwing
sh -n customize.sh post-fs-data.sh service.sh uninstall.sh action.sh tests/sim_test.sh
node --check webroot/app.js
```

Read-only device inventory (run as root for complete coverage):

```sh
sh tools/inventory.sh
su -c 'sh tools/inventory.sh' > xaga-inventory.txt
```

### On-device checks

The commands below run on the phone as root. Through ADB, wrap them as:

```sh
adb shell "su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing status'"
```

#### 1. Basic health check

```sh
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing version'
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing status'
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing ui-state'
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing doctor'
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing log 40'
```

Expected when no game is open:

- Version matches the installed release.
- `Watcher: running`.
- Selected mode is `B` by default.
- Active profile is `normal`.
- `sconfig` is `-1` on stock xaga at boot.
- GPU OPP lock shows disabled.

#### 2. Manual apply and restore

```sh
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing apply game --manual'
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing status'
```

Expected in Mode B:

- Active profile is `game` with `manual=1`.
- Thermal `sconfig` is `10`.
- CPU minimum frequencies are raised.
- GPU stack OPP lock is active (for BGMI’s 90% target, index `8`).
- The vendor `mi_thermald` service stays running in Mode B.
- The log has a `telemetry[apply]` line with temperatures, CPU bounds, GPU state, and cooling states.

Restore:

```sh
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing apply normal'
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing status'
```

Expected:

- Active profile is `normal`.
- Thermal `sconfig` is `0` (normal profile restored).
- GPU OPP lock is disabled.
- If Mode C was active, `mi_thermald` is running again and `vendor_thermal=active`.
- `snapshot.tsv` is removed.

#### 3. Automatic BGMI detection and restore

1. Ensure Mode B is selected.
2. Launch BGMI.
3. Wait about 4–6 seconds.

```sh
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing status'
```

Expected:

- `Active profile: game`
- `mode=B`
- `pkg=com.pubg.imobile`
- `profile=bgmi`
- `manual=0`
- Thermal `sconfig` is `10`.
- GPU stack OPP lock is active for the BGMI target (index `8`, about 773 MHz for the 90% target on xaga).

4. Press Home or leave BGMI.
5. Wait about 5–8 seconds and check status again.

Expected:

- Active profile is `normal`.
- `sconfig` is `0` (normal profile restored).
- GPU OPP lock is disabled.
- The active snapshot is removed.

#### 4. Per-game override

In the WebUI, open **Automatic game switching → Mode for each game**, set **BGMI** to **C · Extreme**, and accept the heat warning. Or run:

```sh
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing config set game_mode_bgmi C'
```

Launch BGMI and wait a few seconds:

```sh
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing status'
```

Expected:

- `mode=C`
- `profile=bgmi`
- Thermal `sconfig` is `10`.
- CPU floors are set to 55% of hardware maximum.
- GPU speed lock holds the top stack OPP (index `0`, 852 MHz on xaga).
- The vendor `mi_thermald` service is paused and `ui-state` reports `vendor_thermal=paused`.
- Hot temperatures do not trigger the heat guard or release the CPU/GPU boost in Mode C.
- Leaving the game restores normal mode and restarts `mi_thermald`.

Reset the override after testing:

```sh
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing config set game_mode_bgmi default'
```

#### 5. Screen-off restore and resume

1. Launch BGMI and confirm gaming mode is active.
2. Turn the screen off with the power button.
3. Wait about 6 seconds and check status from ADB/root shell.

Expected while the screen is off:

- Active profile is `normal`.
- Stock values are restored.
- `sconfig` is `0` (normal profile restored).

4. Turn the screen on and unlock back into BGMI.
5. Wait about 4 seconds.

Expected:

- Gaming mode and the selected mode return automatically.
- A fresh snapshot is created without duplicating entries.

#### 6. Keep game boost steady (strict hold)

Default `strict_hold=auto` holds settings in Modes B and C. Mode B uses the heat guard when the phone gets hot; Mode C is CoolWing-style, pauses `mi_thermald`, and has no heat guard.

1. Set BGMI override to Mode C (or use Mode B) and launch BGMI with cooling ready.
2. While BGMI is active, check:

```sh
su -c 'cat /sys/class/thermal/thermal_message/sconfig'
su -c 'cat /proc/gpufreqv2/fix_target_opp_index'
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing log 30'
```

Expected:

- `sconfig` stays `10`.
- In Mode B, GPU speed lock stays active while cool; if the heat guard activates, it is released and restored after cooling.
- In Mode C, `mi_thermald` is paused and the GPU speed lock stays active regardless of temperature until the game ends.
- The log records a throttled `strict hold re-asserted` summary if heat control tries to lower CPU/GPU settings, plus a session summary on exit.

Optional drift test while Mode C is active and BGMI is in front:

```sh
su -c 'echo 1600000 > /sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq'
sleep 4
su -c 'cat /sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq'
```

Expected: the value returns to the Mode C ceiling (`2000000` on xaga) and the log shows `strict hold re-asserted`. Only test this with cooling. For Mode B with `strict_hold=auto`, CPU limits are held too; if the phone is genuinely hot, the heat guard will instead log `heat guard active`, restore stock CPU/GPU limits and vendor normal `sconfig=0`, and resume only after cooling.

#### 7. Helpers and notifications

- **Stable GPU speed** (default on): launch a game and confirm `fix_target_opp_index` shows a fixed STACK OPP index (for example `8` for BGMI Mode B, or `0` for Mode C); exiting leaves it disabled again. In Mode B, entering the heat guard also releases it until the phone cools.
- **Lower screen brightness**: enable the helper, set a cap such as 60%, set screen brightness higher than that, launch a game, and confirm brightness is capped while gaming and restored on exit.
- **Limit charging while gaming**: enable the helper, launch a game, and confirm charging current is capped or charging pauses at the configured battery level, then restores on exit.
- **Send test notification**: use the button in **Technical details** or run:

```sh
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing notify test'
```

The helper status line in the WebUI shows `Ready` when the phone supports it or `Not available on this phone` when the helper is skipped.

#### 8. Reset to defaults

```sh
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing config reset'
```

This removes `user.conf` and restores default settings. If a game profile is active, it also returns to normal mode.

### What to collect for a bug report

```sh
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing version'
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing status'
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing doctor'
su -c 'sh /data/adb/modules/hyperwing/bin/hyperwing log 80'
```

Attach those outputs with your ROM/kernel version and steps to reproduce.

## Troubleshooting

- **WebUI bridge unavailable** — open HyperWing from your root manager's WebUI host, or use the CLI with `su -c`.
- **Watcher not running** — start it with `sh /data/adb/modules/hyperwing/bin/hyperwing daemon start` and inspect `hyperwing log 80`.
- **Game not detected** — check `hyperwing foreground`, confirm the package in `hyperwing packages`, or add it to `extra_packages`.
- **No writes applied** — run `hyperwing doctor` and `hyperwing scan` to verify which nodes exist on your ROM/kernel.
- **Extreme heat** — use Mode B or A, enable cooling, or restore normal with the WebUI/CLI. Mode C deliberately pauses `mi_thermald` and skips the heat guard while active (CoolWing-style), so leaving the game or pressing Back to normal restarts the vendor thermal service.

## Uninstall and rollback

Disable or remove the module in your root manager. `uninstall.sh` stops the watcher, restores any active snapshot, restarts `mi_thermald` if Mode C had paused it, and removes `/data/adb/hyperwing`. Stopping the watcher with `daemon stop` also restores normal values and the vendor thermal service.

## Documentation

- [`docs/device-notes.md`](docs/device-notes.md) — xaga probe order, verified node behavior, and live test notes.
- [`docs/hyper-ai-comparison.md`](docs/hyper-ai-comparison.md) — HYPER AI analysis and HyperWing design decisions.
- [`CHANGELOG.md`](CHANGELOG.md) — release history.
- [`update.json`](update.json) — current update manifest.

## License

[MIT](LICENSE) © 2026 HyperWing contributors
