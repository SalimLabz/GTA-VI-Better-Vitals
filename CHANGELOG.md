## Better Vitals 2.1.6 — Test build

- Stamina and focus icons pulse red whenever their values decrease; no critical threshold required.
- Rounded right edges for normal focus and stamina bonus fills, including partial fills.
- Refined original lung icon and glacier-blue oxygen fill. Oxygen remains visible while breath recovers after surfacing.
- Installer displays the BV application icon, identifies previous installations, and offers confirmed uninstall with a backup. Fresh installs have no uninstall option.
- Manual installation archive contains only Better Vitals Setup.exe and Resources. Separate canonical Windows archive preserves existing automatic update compatibility.
- Existing radar behavior, calibration, settings and automatic updates retained.

Candidate build: in-game behavior requires validation. Use the Setup archive for manual installation.

## Better Vitals 2.1.5 — Test build

- Oxygen is retained after surfacing until fully refilled; native breath progress is sampled throughout recovery. It returns to stamina after a full sample. If the engine resets or stops providing breath values, a bounded visual recovery matches the approximately three-second refill observed in gameplay.
- Light-blue oxygen bar replaces stamina in its original slot, with directional lung pulses and rounded focus end.
- Installer preview uses the supplied artwork with the surrounding dark image mat removed.
- Successful upgrades show the installed version changelog and previous-to-current version; fresh installs and same-version repairs show guidance and GitHub support links instead.
- Existing radar behavior, settings and calibration preserved.

Candidate build: automated tests verify the state machine and installation scenarios; live oxygen recovery remains to be validated.

## Better Vitals 2.1.4 — Test release

- Oxygen replaces stamina underwater and restores the normal stamina slot on surfacing.
- Light-blue oxygen fill, original lung pictogram, red/blue directional icon pulses.
- Rounded right edge for focus, including bonus and boost states.
- Installer uses the supplied in-game HUD reference with aligned labels.
- Includes 2.1.3 candidate's optional Page Up setting (hud_toggle_key=0).
- Existing radar, load screen, health, stamina and focus tracking retained.

Test build: underwater transitions, direction pulses and focus shape still need in-game verification.
This prerelease is not the public stable automatic-update target.

## Better Vitals 2.1.3 candidate

- Underwater-only oxygen strip using observed remaining/consumed values. Native semantics need live confirmation.
- Optional Page Up disable through `hud_toggle_key=0` in `BetterVitals/settings.ini`.
- Existing radar and vitals behavior retained. No native cash/ammo widget relocation.

## Better Vitals 2.1.2

- Fix the remaining false health bonus caused by a persisted normal-health value and an incompatible native health base scale.
- Track normal health from the first coherent current-session maximum; distinguish rank progression from same-rank capacity increases. The reported normal 50/50 and boosted 100/100 sequence is explicitly covered by regression tests.
- Ignore a transient current-health read above a stale maximum until the next coherent cap sample.
- Existing radar, loading gate, weapon wheel, stamina, focus, installer and automatic updates remain intact.
- Limitation: an already-active health bonus at session entry cannot be independently identified until a capacity transition is observed. Direct same-rank permanent cap edits cannot always be distinguished from bonuses. Actual game validation pending.

## Better Vitals 2.1.1

- Use the engine's normal health cap when available to prevent phantom health bonuses caused by stale calibration. Actual health reserve remains dependent on the native total capacity.
- Keep the HUD hidden during initial loading until gameplay radar is confirmed. Native loading flag blocks premature reveal; verified fallback for unavailable radar helper.
- No changes to the established in-game radar, radio, weapon wheel, stamina or focus behavior.
- Native signals validated against SDK signatures; in-game behavior still requires confirmation.

# Changelog

## 2.1.0 — Stable

A consolidated release based on the validated 2.2.16 build. This supersedes the intermediate development releases since 2.0.0.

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

Windows automated build/installation tests are required before publication. Live gameplay validation applies to the underlying 2.2.16 HUD; the new installer has not been tested on every player's Windows configuration.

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

