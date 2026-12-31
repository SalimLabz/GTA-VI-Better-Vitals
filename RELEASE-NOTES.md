# Better Vitals 2.2.2 — Seamless fill and menu test
- Replace the two-piece partial fill with a single texture region at continuously animated widths; preserve normal and actual bonus colors, and moderate end rounding.
- Confirmed covering-screen state takes priority over weapon wheel. Request a transparent repaint of the HUD area when hidden.
- Keep the 2.2.1 native readings, no external HUD helper, no shortcuts, automatic updater and setup.
- Experimental build only. In-game verification pending: partial stamina/focus, real bonuses, pause/menu, radio/dialogue, diving and weapon wheel. The repaint request depends on ViceHook publishing a new frame.
