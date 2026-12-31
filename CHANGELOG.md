# Changelog

## 3.0.1 — Stable

- Fixed bonus-gauge refill moving backward after the notch, preserving the animation phase during brief radar hiding and frame stalls.
- Restored the approved branded update notification, including the version numbers, graphical arrow and green check.
- Fixed Tequila automatic updates by waiting for live game processes to exit while retaining file-lock, checksum and rollback protections.

Validation: 92 Windows Rust tests passed, package and shutdown checks passed, and the project owner validated the fixes in live gameplay on Tequila.

## 3.0.0 — Native HUD and visual update

### Native HUD and visibility
- In-process Rust HUD renderer using VISE's native HUD callback and native gameplay/radar state.
- HUD hides with the minimap, during loading, covered screens and menus; an independent freshness gate prevents stale gameplay frames from appearing over pause.
- No screen capture, external HUD helper or mod hotkeys. The existing installer and automatic updater are retained.

### Vitals and bonus animations
- Redesigned bonus depletion and refill for health, stamina and focus.
- The bonus notch disappears when its filled reserve is depleted. Normal refill reaches the end of the bar before the bonus rebuilds from right to left, moving the notch.
- Smooth transitions, continuous rounded fills and antialiased HUD icons, including warning and bonus variants.
- Existing native bonus detection, character-specific vitals, oxygen recovery and armor behavior retained.

### Update notification and installer
- New rounded purple Better Vitals update card with the official BV logo, bold title, green success check, and smooth slide/fade animation.
- Graphically drawn arrow between old and new version numbers fixes the missing-glyph question mark.
- Plug-and-play installation, update and uninstall with previous settings preserved.

Compatibility: full native HUD rendering and independent pause handling require the supported VISE HUD callback. Legacy ViceHook fallback remains available; its independent pause behavior is not guaranteed. Gameplay test recommended before declaring stable.


## 2.2.0 — Stable

Consolidated release covering the changes since 2.1.2.

### New features
- Dynamic light-blue oxygen gauge replaces stamina while diving, and stays visible during recovery until oxygen is full.
- Refined lung icon, red depletion pulses and blue recovery pulses.
- Fully automatic, plug-and-play operation: removed all dedicated mod keyboard shortcuts (Page Up, Page Down, F12). HUD visibility follows the minimap and focus calibration runs automatically.

### HUD improvements
- Smoother depletion and recovery across health, stamina, focus and oxygen; visual interpolation does not change native values.
- Consistent subtle rounded edges across normal and bonus fills, including the right side of the focus and stamina gauges.
- Stamina and focus icons pulse red throughout depletion, not only when critically low.
- Improved visual consistency and transitions; radar synchronization, loading safeguards, accurate bonus tracking and character-switch handling retained.

### Installer improvements
- Updated HUD preview with the in-game bar design, icons, transparent background and aligned labels.
- Automatic detection of existing installations; version changelog on upgrade, GitHub support links on fresh installation.
- Integrated uninstall option for existing installations, with confirmation and backup of owned files.
- Official Better Vitals application icon; bilingual graphical installer and automatic updates retained.

### Download package
- Extract the Setup ZIP: just **Better Vitals Setup.exe** and a **Resources** folder at the top level. Keep both together.
- The separate Windows ZIP and SHA-256 files are for the existing automatic update mechanism and integrity verification.

### Installation
Close the game and launcher, extract the complete Setup ZIP, run the installer and select the folder containing ViceHook.dll. Keep the minimap enabled and turn off native Player Vitals in the game's interface settings.
Existing settings and calibration are preserved. No mod keyboard shortcuts are required.

**Security notice:** The installer is unsigned. Microsoft's review of the previous installer remains pending. If your antivirus reports a threat, do not run the file or disable your protection; report the detection on GitHub.

Automated Windows build and package checks are not a substitute for in-game compatibility testing.

## 2.1.0 — Stable

The consolidated stable release succeeding 2.0.0.

### HUD synchronization
- Follows the actual on-screen minimap instead of assuming visibility from controls or dialogue state.
- Independent, click-through desktop HUD renderer; radar detection and drawing do not depend on slowed game time. No DirectX hook.
- Hides when the minimap disappears in radio, inspection, dialogue, menus and other contexts; visible radar takes priority over generic interaction signals. Right-click alone no longer hides vitals.
- Preserves the weapon/item wheel exception and hard protection for pause, loading, cutscenes and other non-gameplay screens.
- Improved transition filtering and radio detection reduce false hides, flicker and delayed reappearance.

### Vitals accuracy and visual polish
- Health and stamina follow native current and maximum values, including changing skills and temporary boosts. Persistent ranks distinguish permanent progression from temporary capacity.
- Improved focus tracking, using rank-based baseline and observed temporary peak, with per-character calibration fallback. Focus boost expiry is inferred from sustained normal refill, not a confirmed native expiry event.
- Character switching refreshes values and character-specific calibration, clears stale boost indicators, armor, heartbeat and transient damage state.
- Corrected normal/bonus proportions, stale damage trails, and low-stamina/focus warnings.
- Colors desaturated by about 20%, fill opacity reduced; original darker bonus colors restored for all three vitals.
- Extended opposing bonus notches with a visible gap, removed stray full-bonus end-cap lines and improved texture joins.

### Performance and stability
- Latest-state-only rendering, skips unchanged redraws and unnecessary radio header captures during ordinary gameplay.
- Staggered optional native queries and suspends slow optional reads during the session, with bounded diagnostic logging. May limit optional adrenaline detection if a query is suspended.
- Improved resilience to transient visibility signals and reduced redundant work. In-game performance depends on the system and other mods.

### Automatic updates
- Checks stable official GitHub releases at game launch, verifies SHA-256 integrity and applies after the game exits and files are unlocked.
- Safe backup, rollback and retry after verified rollback for temporary file locks; preserves settings and character calibration.
- Verified updater scripts are unblocked individually without changing system policy.
- English in-game confirmation: **Better Vitals updated successfully**, with bold version numbers and an arrow.

### Redesigned Windows installer
- New graphical installer with English and French interface, pastel gradient theme, animated page transitions and real installation progress.
- Automatic detection of a supported existing installation, with manual folder selection.
- Automatic updates and visual radar tracking are built-in, not optional installer features.
- Preserves existing preferences and calibration, backs up the old installation, verifies file integrity and refuses installation while the game is running.
- Extract the entire archive and launch **Better Vitals Setup.exe**. Keep the minimap enabled and disable native Player Vitals in Settings → Interface → Player / Vehicle Status.

Windows release verification: 60 Rust tests passed, renderer and installer checks passed, 66 payload hashes verified. The underlying HUD was accepted in user gameplay testing; the new installer and all display configurations have not been verified on every PC.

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
