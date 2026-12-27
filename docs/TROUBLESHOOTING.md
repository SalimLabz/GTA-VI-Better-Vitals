# Troubleshooting — 2.1.0

- **No compatible folder found:** click Browse in Better Vitals Setup.exe and select the exact mods directory containing `ViceHook.dll`. Install ViceHook separately if missing.
- **Duplicate bars:** disable Player Vitals in Settings → Interface → Player / Vehicle Status. Leave the minimap enabled.
- **HUD absent:** press Page Up once, check ViceHook.log for the Better Vitals 2.1.0 loading line, and confirm the supported game build. Other launchers are not runtime-verified.
- **Unexpected HUD hiding or flicker:** include the situation, visible/hidden minimap state, weapon/item wheel or radio state, reproduction steps, and ideally a short clip. 2.1.0 follows actual on-screen radar visibility, with a weapon/item wheel exception and hard non-gameplay protections. Exclusive fullscreen and other display configurations have not all been verified.
- **Focus appears desynchronized:** compare against the native focus gauge temporarily. If the native focus is visibly full and unboosted, use Page Down for the current character. Focus uses a rank-derived baseline and observed boost peak, not a confirmed native maximum.
- **Armor/adrenaline:** armor is hidden if its maximum cannot be safely determined. Adrenaline gold follows observed consumption and correlated stats; an effect already active on startup or a suspended slow optional query may limit detection.
- **No automatic update:** check the installed version and the log at `%LOCALAPPDATA%\GTA VI Better Vitals\auto-update.log`. Updates apply after game exit and show a notification on the next launch. 2.0.0 has no updater; intermediate 2.2.x builds require the one-time manual install of 2.1.0.
- **Installer/update failure:** extract a fresh official archive, close the game and launcher, and retry. Do not mix package versions or change global PowerShell execution policy. Previous backups are retained.
- **Old Lua edition:** use the new installer to migrate recognized files; do not activate both editions.

[Installation guide](../INSTALLATION.md) · [Report an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose)
