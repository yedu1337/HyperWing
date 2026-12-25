# Changelog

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
- HYPER AI comparison notes and release automation.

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
