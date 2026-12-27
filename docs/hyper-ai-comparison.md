# HYPER AI comparison and HyperWing decisions

Inspected archive: `HYPER AI - Version 9.zip` (extracted outside the project for read-only analysis).

## What HYPER AI contains

- Module identity `hyperai_chozen`, name `HYPER AI - CHOZEN`, version `version-9`, authors Scorpion & Akish. It targets the Chozen ROM (Recode/HyperOS style) rather than `xaga`/MT6895 stock or custom kernels.
- Native aarch64 helper binaries `bin/chozen_s`, `bin/chozen_m`, `bin/chozen_p`, and `bin/chozen_w`, plus an ELF binary stored as `assets/scorpion3.sh`.
- A ROM gate and integrity self-check: strings and symbols show `Chozen ROM Only Allowed` / `Chozen ROM not found`, SHA-256 file checks, and `rm -rf /data/adb/modules/hyperai_chozen` responses to tampering.
- `customize.sh` requires a Meta Module on KernelSU/APatch, removes packages named `scorpion.injector` / `hyper.chozen`, installs a bundled `ScorpioNToast.apk` into `/system/app`, and restores old config files on updates.
- `post-fs-data.sh` runs `chozen_p`, sets vendor display/performance props (`ro.vendor.display.svi=1`, `ro.vendor.perf.scroll_opt=1`, `ro.vendor.fps.switch.thermal=false`) and wipes package/dalvik caches.
- `service.sh` waits for login and starts `chozen_s` in the background.
- `action.sh` launches KSUWebUIStandalone or WebUI X.
- The WebUI loads Google Fonts and Font Awesome from CDNs, uses an obfuscated `script.js`, and exposes CPU/GPU mode pickers, panel/toast notification toggles, sleeping mode, charging mode and slow-charge level, a performance app list, device info, and a system-optimization/debloat list.

## What its native engine does

- Foreground detection via `dumpsys window` plus `assets/applist.txt` (PUBG/BGMI, Genshin Impact, Call of Duty titles).
- Fixed MediaTek-style paths such as `/sys/class/devfreq/13000000.mali/*`, GED boost nodes, CPU policy paths, and `/sys/class/thermal/thermal_zone*`.
- CPU governor switching among performance/schedutil/powersave/conservative and vendor governors; GPU devfreq governor/min/max/polling-interval changes; GED boost level writes.
- Stops/starts `thermal` and `thermal_manager`, toggles `cmd thermalservice override-status 0|1`, and toggles `cmd power set-fixed-performance-mode-enabled true|false`.
- Notification delivery through the bundled `scorpion.toast` app plus `am start` extras.

## Risks and incompatibilities for Redmi K50i

- The ROM gate rejects non-Chozen ROMs; our target reports `ro.product.name=xagain` with no Chozen ROM identity.
- Several target paths are absent on xaga: `/sys/class/devfreq/13000000.mali/*` does not exist (only `mtk-dvfsrc-devfreq` is present), while GED nodes, CPU governors and `thermal_message` differ.
- Disabling thermal services, overriding thermal status and forcing fixed-performance mode are global, non-snapshotted changes that can leave the device hot or unstable.
- Tamper handling deletes the module directory; cache wiping, persistent boot props, bundled APK installation and package removal are intrusive for daily use.
- The WebUI depends on remote CDNs and ships an obfuscated script.

## What HyperWing adopted

- **Automatic foreground switching** was already covered by HyperWing's shell watcher, with broader dynamic PUBG variant discovery and per-game profiles.
- **Screen-state awareness**: added `screen_off_restore=1`, which restores stock when the screen turns off during a game and re-applies gaming mode when the screen returns.
- **Drift re-assertion**: added `strict_hold` (`auto` = Modes B and C, `1` = all modes, `0` = off), which pins CPU bounds, GPU lock and schedutil tuning without disturbing the stock snapshot. Mode B pauses boost with a heat guard when hot; Mode C is CoolWing-style and skips the heat guard.
- **Set-once per-game behavior**: added `game_mode_bgmi`, `game_mode_pubgm`, `game_mode_newstate` overrides (`A`/`B`/`C`/`default`) in the WebUI and CLI.
- **Live config behavior**: watcher ticks read the current config, and changing mode, overrides or helpers while gaming re-applies immediately; the WebUI polls state and logs.
- **Clean notifications**: kept Android's standard `cmd notification post`, avoiding a bundled APK or accessibility service.

## What HyperWing deliberately did not adopt

- No ROM gate or Chozen-only paths, no bundled native binaries or APKs, and no WebUI CDN dependencies.
- No global thermal-service patching or permanent stubs; Mode C only pauses the userspace `mi_thermald` service while active with a clear CoolWing-style heat warning and restarts it on exit. No `thermalservice`/`fixed-performance-mode` overrides, no governor switching, no GED boost writes, no logd control, no boot prop rewrites, no cache deletion, no debloat list, and no destructive tamper cleanup.
- All actual sysfs writes remain runtime-discovered, optional, snapshotted once per boot and restored on exit.

**Conclusion:** HYPER AI is a Chozen-ROM-specific native tuning engine with useful automation ideas but unsafe and incompatible mechanisms for this device. HyperWing already matched or safely improved on its useful behaviors; no HYPER AI code or assets need to be imported.
