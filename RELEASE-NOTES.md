## Better Vitals 2.1.1

- Use the engine's normal health cap when available to prevent phantom health bonuses caused by stale calibration. Actual health reserve remains dependent on the native total capacity.
- Keep the HUD hidden during initial loading until gameplay radar is confirmed. Native loading flag blocks premature reveal; verified fallback for unavailable radar helper.
- No changes to the established in-game radar, radio, weapon wheel, stamina or focus behavior.
- Native signals validated against SDK signatures; in-game behavior still requires confirmation.
