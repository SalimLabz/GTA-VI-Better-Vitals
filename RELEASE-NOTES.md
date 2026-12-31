# Better Vitals 2.2.1 — Native HUD (test build)

Experimental update for the supported 1.0.2.1 game build. Not a stable release.
- In-process Rust HUD state reader backed by validated native minimap and HUD slots.
- Removed screen capture and both external HUD helper executables; draw through ViceHook.
- Read native health, stamina and focus bonus flags. Only show a reserve boundary when the native flag and capacity support it.
- Read native oxygen slot and breath values, retain existing recovery fallback when native status bars are disabled.
- Retain automatic updates, installer, uninstall, existing visual design and smooth animations.
- Installation backs up previous Better Vitals files and removes the old HUD helpers.
- No mod keyboard shortcuts.

Test minimap visibility, loading, menus, weapon wheel, dialogue/cutscenes, character changes, bonuses and diving with native player status disabled. Unknown radar state fails closed; no memory writes. Game behavior and performance are unverified until tested.

HUD Manager state layout reference: pdkomito/hud-manager-gta6 (MIT); notice included in payload.
