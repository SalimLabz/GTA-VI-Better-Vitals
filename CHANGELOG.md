# Changelog

## 1.2 — Stable

**Baseline:** ViceHUD 0.6.36, validated by the maintainer in game.

### Added
- Subtle 160 ms ease-out fade when the HUD returns from a hidden state.
- Unified opacity for every texture, icon, fill, border and fallback primitive.
- Configurable `reappearFadeMs`; set to 0 to disable the animation.
- Public branding: GTA VI Better Vitals.
- Optional Silent download, keeping all visual feedback.

### Preserved
- Instant disappearance; an interrupted fade restarts on the next appearance.
- All inspection, dialogue, menu and wheel handling from 1.0.
- Existing assets, warning timing, layout, calibration and performance safeguards.
- Internal mod ID/folder `vicehud` for upgrade compatibility.

### Validation
- HD and fallback simulated Lua regression suites pass.
- Original texture and heartbeat bytes are unchanged from 0.6.36.
- Silent edition disables audio playback only; it is a configuration variant, not a separately game-tested build.

## 1.0 — Previous release

**Baseline:** ViceHUD 0.6.35 (original internal identifiers and version preserved).

### Fixed
- Collectible inspection stays hidden across front/back card flips using a latched session.
- Alternate nonzero interaction states, active item tasks and a validated inspection-camera baseline can hold the session.
- Three confirmed inactive polls and a 600 ms hold prevent premature exits; 300 ms global exit confirmation reduces flicker.
- Missing readings do not immediately release the inspection; prolonged missing data has a fail-open safeguard.
- Inspection state changes are written to the diagnostics log.

### Inherited features
- Weapons/items quick-select allow-list; confirmed pause, wardrobe, inspection and conversation states retain priority.
- Wardrobe anti-flicker confirmation, conversation detection and native inspection fallback.
- HD three-gauge strip; dynamic temporary boosts, discreet moving notch, continuous drain/refill and acquisition pulse.
- Health-only progressive damage trail; icon loss/gain pulses for all vitals.
- Critical visual warning and optional natural double-heartbeat with recovery fade.
- Throttled memory reads, automatic FPS protection, manual toggle and diagnosis.

### Known limitations
- The previous release appears immediately upon confirmed return; the 160 ms fade is specific to 1.2.
- Menu and cinematic detection is build-dependent and heuristic. Not all screens are guaranteed to hide the HUD.
