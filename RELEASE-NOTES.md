# Better Vitals 2.1.0

A consolidated release based on the validated 2.2.16 build. This supersedes the intermediate development releases since 2.0.0.

## HUD synchronization
- Follows the actual on-screen minimap instead of assuming visibility from controls or dialogue state.
- Independent, click-through desktop HUD renderer; radar detection and drawing do not depend on slowed game time. No DirectX hook.
- Hides when the minimap disappears in radio, inspection, dialogue, menus and other contexts; visible radar takes priority over generic interaction signals. Right-click alone no longer hides vitals.
- Preserves the weapon/item wheel exception and hard protection for pause, loading, cutscenes and other non-gameplay screens.
- Improved transition filtering and radio detection reduce false hides, flicker and delayed reappearance.

## Vitals accuracy and visual polish
- Health and stamina follow native current and maximum values, including changing skills and temporary boosts. Persistent ranks distinguish permanent progression from temporary capacity.
- Improved focus tracking, using rank-based baseline and observed temporary peak, with per-character calibration fallback. Focus boost expiry is inferred from sustained normal refill, not a confirmed native expiry event.
- Character switching refreshes values and character-specific calibration, clears stale boost indicators, armor, heartbeat and transient damage state.
- Corrected normal/bonus proportions, stale damage trails, and low-stamina/focus warnings.
- Colors desaturated by about 20%, fill opacity reduced; original darker bonus colors restored for all three vitals.
- Extended opposing bonus notches with a visible gap, removed stray full-bonus end-cap lines and improved texture joins.

## Performance and stability
- Latest-state-only rendering, skips unchanged redraws and unnecessary radio header captures during ordinary gameplay.
- Staggered optional native queries and suspends slow optional reads during the session, with bounded diagnostic logging. May limit optional adrenaline detection if a query is suspended.
- Improved resilience to transient visibility signals and reduced redundant work. In-game performance depends on the system and other mods.

## Automatic updates
- Checks stable official GitHub releases at game launch, verifies SHA-256 integrity and applies after the game exits and files are unlocked.
- Safe backup, rollback and retry after verified rollback for temporary file locks; preserves settings and character calibration.
- Verified updater scripts are unblocked individually without changing system policy.
- English in-game confirmation: **Better Vitals updated successfully**, with bold version numbers and an arrow.

## Redesigned Windows installer
- New graphical installer with English and French interface, pastel gradient theme, animated page transitions and real installation progress.
- Automatic detection of a supported existing installation, with manual folder selection.
- Automatic updates and visual radar tracking are built-in, not optional installer features.
- Preserves existing preferences and calibration, backs up the old installation, verifies file integrity and refuses installation while the game is running.
- Extract the entire archive and launch **Better Vitals Setup.exe**. Keep the minimap enabled and disable native Player Vitals in Settings → Interface → Player / Vehicle Status.

Windows automated build/installation tests are required before publication. Live gameplay validation applies to the underlying 2.2.16 HUD; the new installer has not been tested on every player's Windows configuration.
