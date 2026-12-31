# Troubleshooting — 3.0.1

- **No compatible folder found:** click Browse in Better Vitals Setup.exe and select the exact mods directory containing `ViceHook.dll`. Install ViceHook separately if missing.
- **Duplicate bars:** disable Player Vitals in Settings → Interface → Player / Vehicle Status. Leave the minimap enabled.
- **HUD absent:** check ViceHook.log for the Better Vitals 3.0.1 loading line, confirm the supported game build and compatible VISE HUD callback. Keep the minimap enabled.
- **Unexpected HUD hiding or flicker:** include the situation, visible/hidden minimap state, weapon/item wheel or radio state, reproduction steps, and ideally a short clip. 3.0.1 follows native game radar and HUD state and uses an independent pause freshness gate with VISE, with a weapon/item wheel exception. Exclusive fullscreen and other display configurations have not all been verified.
- **Focus appears desynchronized:** compare against the native focus gauge temporarily. Report the native and mod gauge values, character, and whether a bonus is active. No manual calibration shortcut is required.
- **Armor/adrenaline:** armor is hidden if its maximum cannot be safely determined. Adrenaline gold follows observed consumption and correlated stats; an effect already active on startup or a suspended slow optional query may limit detection.
- **No automatic update:** check the installed version and the log at `%LOCALAPPDATA%\GTA VI Better Vitals\auto-update.log`. Updates apply after game exit and show a notification on the next launch. 2.0.0 has no updater; supported 2.1.x, 2.2.x and 3.0.0 builds should update automatically if their updater is intact. If the older Tequila updater fails while closing the game, use the 3.0.1 Setup ZIP once.
- **Installer/update failure:** extract a fresh official archive, close the game and launcher, and retry. Do not mix package versions or change global PowerShell execution policy. Previous backups are retained.
- **Antivirus warning:** do not run a quarantined or flagged installer or disable protection. Report the exact detection and archive name to the project.
- **Old Lua edition:** use the new installer to migrate recognized files; do not activate both editions.

[Installation guide](../INSTALLATION.md) · [Report an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose)
