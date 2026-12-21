# Troubleshooting

- **No compatible folder found:** select B and enter the directory containing ViceHook.dll, or a nearby launcher root. Install ViceHook separately if missing.
- **Duplicate bars:** disable Player Vitals in Settings → Interface → Player / Vehicle Status. Leave the minimap enabled.
- **HUD absent:** press Page Up once, check ViceHook.log for the Better Vitals loading line, and confirm the supported game build. Other launchers are not runtime-verified.
- **Unexpected HUD hiding or flicker:** include the situation (menu, phone call, cutscene, interaction, wheel), how to reproduce it, and ideally a short clip. The mod uses context detection, not a fully synchronized native radar state.
- **Armor/adrenaline:** armor is hidden if its maximum cannot be safely determined. Adrenaline gold follows observed consumption and correlated stats; an effect already active on startup may not be recognized.
- **Update failure:** use a fresh official archive, close the game and launcher, and retry. Checksums and backups protect existing installations. If installing manually, preserve the calibration and settings.
- **Old Lua edition:** run the 2.0 installer to migrate recognized files; do not activate both editions.

[Report an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose).
