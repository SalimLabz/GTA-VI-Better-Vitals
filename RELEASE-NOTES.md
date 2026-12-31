# Better Vitals 3.0.0

## Native HUD and visibility
- In-process Rust HUD renderer using VISE's native HUD callback and native gameplay/radar state.
- HUD hides with the minimap, during loading, covered screens and menus; an independent freshness gate prevents stale gameplay frames from appearing over pause.
- No screen capture, external HUD helper or mod hotkeys. The existing installer and automatic updater are retained.

## Vitals and bonus animations
- Redesigned bonus depletion and refill for health, stamina and focus.
- The bonus notch disappears when its filled reserve is depleted. Normal refill reaches the end of the bar before the bonus rebuilds from right to left, moving the notch.
- Smooth transitions, continuous rounded fills and antialiased HUD icons, including warning and bonus variants.
- Existing native bonus detection, character-specific vitals, oxygen recovery and armor behavior retained.

## Update notification and installer
- New rounded purple Better Vitals update card with the official BV logo, bold title, green success check, and smooth slide/fade animation.
- Graphically drawn arrow between old and new version numbers fixes the missing-glyph question mark.
- Plug-and-play installation, update and uninstall with previous settings preserved.

Compatibility: full native HUD rendering and independent pause handling require the supported VISE HUD callback. Legacy ViceHook fallback remains available; its independent pause behavior is not guaranteed. Gameplay test recommended before declaring stable.
