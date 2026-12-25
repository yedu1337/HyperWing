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
- **Keep game boost steady** (`strict_hold`) — stops heat control from lowering the gaming settings while you play. Defaults to **Automatic** so only Extreme mode is kept steady; Relaxed Gaming stays under normal heat management.
- **Screen-off restore** — restores stock when the screen turns off during a game and resumes gaming mode when it returns.
- **Snapshot and exact restore** — every touched node is recorded once per boot and restored on exit, watcher stop, module removal, or reboot.
- **Local WebUI + CLI** — controls, live state, diagnostics, logs, and helper settings without cloud dependencies.
- **Broad root-manager support** — shell-based module with no system mounts and no device-specific binaries.

## Modes

Modes live in [`config/profiles.conf`](config/profiles.conf); percentages are relative to each CPU cluster's own `cpuinfo_max_freq`. Per-game tightening overrides live in [`config/game_profiles/`](config/game_profiles).

| Mode | `sconfig` | CPU bounds | GPU target | Behavior |
| --- | --- | --- | --- | --- |
| **A — Stock+** | unchanged | stock | stock | Keeps stock thermal policy, CPU bounds, and GPU policy; applies responsive schedutil tuning and optional helpers. |
| **B — Relaxed Gaming** | `9` (fallback `13 16`) | floor 35%, max 100% | 85% (BGMI 90%) | Balanced gaming profile. The device thermal service still manages heat for long sessions. |
| **C — Extreme** | `10` (fallback `13 9`) | floor 55%, max 100% | 100% | **Warning:** relaxes heat protection for maximum sustained performance. High heat, battery wear, stuttering, or shutdown risk. Use a cooler. Requires confirmation in the WebUI. |

If a `sconfig` value is rejected, HyperWing tries the configured fallback values in order and logs the result.

## Automation

All automation is set-once. The watcher reads the current settings each tick, and changes made from the WebUI/CLI while a game is active are re-applied immediately.

| Setting | Default | What it does |
| --- | --- | --- |
| `thermal_mode` | `B` | Selected mode used by games without a per-game override. |
| `game_mode_bgmi` / `game_mode_pubgm` / `game_mode_newstate` | `default` | `A`, `B`, `C`, or `default` (follow selected mode). Applied automatically when that profile is in front. |
| `strict_hold` | `auto` | `auto` holds CPU bounds, GPU lock, and schedutil tuning for Mode C only; `1` holds every mode; `0` disables hold. Corrections never replace the stock snapshot. |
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

- `helper_gpu=1` — locks the closest GPU OPP for modes B/C through `/proc/gpufreqv2/fix_target_opp_index` (or falls back to a GPU devfreq node). The original state (`-1` when free-running or the fixed index) is restored exactly.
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
- **Automatic behavior** — return to normal when the screen turns off and keep game boost steady.
- **Optional helpers** — stable GPU speed, lower screen brightness, charging limit, faster CPU response, and storage performance tweaks.
- **Technical details** — read-only troubleshooting information with explanations for the heat-control file, heat policy value, GPU speed lock, screen state, battery, kernel, settings folder, and activity log.
- **Main controls** — master switch, Start gaming mode now, Back to normal, Refresh game detection, and live status.

## CLI

Run as root on device:

```sh
sh /data/adb/modules/hyperwing/bin/hyperwing status
sh /data/adb/modules/hyperwing/bin/hyperwing ui-state
sh /data/adb/modules/hyperwing/bin/hyperwing scan
sh /data/adb/modules/hyperwing/bin/hyperwing config list
sh /data/adb/modules/hyperwing/bin/hyperwing config get thermal_mode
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
```

## Configuration keys

Defaults live in [`config/hyperwing.conf`](config/hyperwing.conf). Overrides are saved in `/data/adb/hyperwing/user.conf`.

`enabled`, `thermal_mode`, `auto_detect`, `watch_interval`, `debounce_enter`, `debounce_exit`, `auto_discover`, `extra_packages`, `disabled_packages`, `screen_off_restore`, `strict_hold`, `game_mode_bgmi`, `game_mode_pubgm`, `game_mode_newstate`, `helper_gpu`, `helper_brightness`, `brightness_cap_pct`, `helper_charge`, `charge_limit_pct`, `charge_current_ma`, `extra_tweaks`, `io_read_ahead_kb`, `io_rq_affinity`, `schedutil_tune`, `schedutil_up_us`, `schedutil_down_us`, `notify`, `reassert`, `log_rotate_kb`, `sconfig_b`, `sconfig_b_fallback`, `sconfig_c`, `sconfig_c_fallback`.

## Runtime state and restore

State lives in `/data/adb/hyperwing/` with mode `700`:

- `user.conf` — your overrides
- `device.env` — probed nodes and device metadata
- `snapshot.tsv` — original values for the active gaming session
- `expected_sconfig` — expected thermal state while gaming
- `active`, `active_pkg`, `active_mode`, `active_profile`, `manual` — runtime state
- `current_fg`, `watcher.pid`, `hyperwing.log` — watcher and diagnostics

A new `boot_id` clears stale runtime state and snapshots because sysfs resets on reboot. Restore writes `scaling_min_freq` first, then `scaling_max_freq`, then remaining nodes; a failed restore keeps the snapshot and sets `dirty` for retry.

## Building and releasing

Build a module ZIP locally:

```sh
sh tests/sim_test.sh
zip -r HyperWing-v0.2.3.zip \
  module.prop customize.sh post-fs-data.sh service.sh uninstall.sh action.sh \
  bin config webroot tools README.md CHANGELOG.md LICENSE docs
```

Release workflow:

1. Bump `version` in `module.prop`, increment `versionCode`, and update `CHANGELOG.md`.
2. Commit and push to `main`.
3. Tag and push:

   ```sh
   git tag v0.2.1
   git push origin v0.2.1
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

Offline simulation with a fake sysfs tree — no device access:

```sh
sh tests/sim_test.sh
```

Syntax checks:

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

## Troubleshooting

- **WebUI bridge unavailable** — open HyperWing from your root manager's WebUI host, or use the CLI with `su -c`.
- **Watcher not running** — start it with `sh /data/adb/modules/hyperwing/bin/hyperwing daemon start` and inspect `hyperwing log 80`.
- **Game not detected** — check `hyperwing foreground`, confirm the package in `hyperwing packages`, or add it to `extra_packages`.
- **No writes applied** — run `hyperwing doctor` and `hyperwing scan` to verify which nodes exist on your ROM/kernel.
- **Extreme heat** — use Mode B or A, enable cooling, or restore normal with the WebUI/CLI.

## Uninstall and rollback

Disable or remove the module in your root manager. `uninstall.sh` stops the watcher, restores any active snapshot, and removes `/data/adb/hyperwing`. Stopping the watcher with `daemon stop` also restores normal values.

## Documentation

- [`docs/device-notes.md`](docs/device-notes.md) — xaga probe order, verified node behavior, and live test notes.
- [`docs/hyper-ai-comparison.md`](docs/hyper-ai-comparison.md) — HYPER AI analysis and HyperWing design decisions.
- [`CHANGELOG.md`](CHANGELOG.md) — release history.
- [`update.json`](update.json) — current update manifest.

## License

[MIT](LICENSE) © 2026 HyperWing contributors
