# Installation and maintenance — 2.1.0

[Latest release](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/latest) · [Back to README](README.md)

![Illustrative graphical installer preview](media/v2.1/setup.webp)

## Requirements
- Windows 10/11 x64, ViceHook 0.18.0+.
- Story Mode, supported game build 1.0.2.1 / timestamp 1794606036, known UI signature b99f876b.
- VODKA is gameplay-tested. Other compatible launcher locations can be selected manually, but gameplay compatibility is not guaranteed.

## Install
1. Close the game and launcher.
2. [Download the official 2.1.0 Windows ZIP](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/download/v2.1.0/GTA-VI-Better-Vitals-2.1.0-Windows.zip) and extract every file into one normal folder.
3. Launch **Better Vitals Setup.exe**. The installer automatically selects a compatible existing location when found. You may browse to the exact mods folder containing `ViceHook.dll`.
4. Click **Install** and wait for confirmation. Existing recognized files are backed up, and settings and calibration are preserved. Visual radar tracking and automatic updates are built in.
5. Start Story Mode.

> [!IMPORTANT]
> Settings → Interface → Player / Vehicle Status → **Player Vitals: Off (None)**. Leave the minimap enabled.

## How automatic updates work

![Update workflow and example notification](media/v2.1/updates.webp)

- The mod checks stable official GitHub releases at game launch.
- A newer version is downloaded and verified using SHA-256, including its payload manifest.
- The updater waits until the game and HUD helpers have exited and files are unlocked. A backup is made before replacement; settings and calibration are preserved.
- On the next game launch, when the HUD can display it, an English pop-up confirms the successful update: **Better Vitals updated successfully**, with bold version numbers and an arrow between the old and new version.
- Failed verification cancels the update; attempted replacements use safe rollback, and a temporary lock can trigger a verified retry.

Check `%LOCALAPPDATA%\GTA VI Better Vitals\auto-update.log` if an update fails. No global PowerShell execution-policy changes are necessary.

**2.0.0 and older:** install 2.1.0 manually once; 2.0.0 has no automatic updater. Users of intermediate 2.2.x development builds also need to install 2.1.0 manually once because of the version consolidation.

For manual maintenance, the extracted package retains the update/uninstall CMD launchers. Close the game and launcher first.

## Uninstall
Run **Uninstall GTA VI Better Vitals.cmd**, select the installation and confirm. Only recognized mod files are moved to a sibling `BetterVitals-Backups` folder. Other mods, ViceHook, game saves and settings are not intentionally modified. Re-enable Player Vitals in the game's interface settings if desired.

## Controls
- **Page Up:** toggle the HUD.
- **Page Down:** confirm full unboosted focus for the current character when the native focus gauge is visibly full.
- To disable only the critical-health heartbeat, set `heartbeat=0` in `BetterVitals/settings.ini` with the game closed.

[Help and troubleshooting](docs/TROUBLESHOOTING.md) · [Report an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose)
