# Changelog

## 2.1.0 — Radar Update

- Better Vitals now follows the game's radar visibility through `IS_RADAR_HIDDEN`.
- The weapon and item wheel remains the sole exception to radar-based hiding.
- Replaced the separate menu, dialogue, inspection and cinematic visibility rules, including the phone and aiming exceptions.
- Removed the independent HUD reveal fade. Synchronization with native radar fades still needs in-game validation.
- Native vitals must still be turned off manually in the game's interface settings.

Windows x64 build and simulated 2.0.0 → 2.1.0 upgrade verified. In-game radar and wheel behavior is pending validation.

[Windows test installer](https://github.com/SalimLabz/GTA-VI-Better-Vitals/actions/runs/51460651410/artifacts/17716857169)

## 2.0.0 — Stable

- Complete native Rust rewrite; lower measured script work than Lua 1.3.
- Better contrast in bright surroundings; separate rounded blue armor gauge.
- Gold adrenaline sweep and brief synchronized pulses on activation and expiry.
- Preserved progressive health loss, red loss icons, color-matched recovery, dynamic bonuses and optional heartbeat.
- Improved visibility handling, including the phone-call exception; menu/inspection/cinematic protection, weapon/item wheel support and reveal fade retained.
- Removed the temporary performance probe, diagnostic shortcut and periodic diagnostic logging.
- Streamlined launcher discovery, installation, migration, update verification, safe rollback and uninstall.
- 18 regression tests and in-game VODKA validation.

## 1.3 — Stable

- Windows install, update and uninstall utilities.
- Heartbeat or Silent option during installation.
- Page Up is the only mod hotkey.
- Automatic menu detection; no diagnostic mode or notifications.
- Automatic calibration with saved normal capacities retained on upgrade where available.
- English runtime, setup and documentation.
- Updated gameplay gallery with minimap close-ups.

## 1.2 — Stable

- Added a subtle 160 ms fade when the HUD returns.
- Preserved immediate hiding, weapon/item wheel visibility and inspection latching.
- Improved transitions between gameplay and interactions.

## 1.0

- Three compact HD vitals beneath the minimap.
- Distinct boost fills, notches and pickup flashes.
- Health damage trail, gain/loss icon pulses and critical heartbeat.
- Context-aware visibility with anti-flicker behavior.
