# Installation and maintenance

## Requirements
- Windows 10/11 x64, ViceHook 0.18.0+.
- Story Mode, game build Xbox Series 1.0.2.1 / timestamp 1794606036, known UI signature b99f876b.
- VODKA is the tested launcher. LARP, Darner, VISE and compatible ViceHook directories may be discovered, but gameplay compatibility is not guaranteed.

## Install
1. Download the Windows ZIP from the [release page](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases) or the [official archive](https://github.com/SalimLabz/GTA-VI-Better-Vitals/raw/main/downloads/GTA-VI-Better-Vitals-2.0.0-Windows.zip).
2. Close the game and launcher. Extract every file to a normal folder.
3. Run **Install GTA VI Better Vitals.cmd**. Choose the detected ViceHook directory, or enter its location manually. The manager validates the folder and prompts again for invalid choices.
4. Choose Heartbeat or Silent. Confirm. Prior recognized Lua or Rust installations are backed up and removed from the active mod folder.
5. Start Story Mode.

> [!IMPORTANT]
> Settings → Interface → Player / Vehicle Status → **Player Vitals: Off (None)**. Leave the minimap enabled.

## Update
Keep all three CMD launchers with the PowerShell manager. Close the game and launcher, run **Update GTA VI Better Vitals.cmd**, select the installation and confirm the stable release. The manager checks the official asset, verifies SHA-256, preserves heartbeat and calibration by default, and rolls back if placement fails. It never installs prereleases or downgrades.

## Uninstall
Run **Uninstall GTA VI Better Vitals.cmd** with the game and launcher closed. Select and confirm. Only recognized mod files are moved into a sibling BetterVitals-Backups folder. Other mods, ViceHook, game saves and configuration are untouched. Re-enable Player Vitals in the game. Previous backups are not automatically reactivated.

## Controls
**Page Up** toggles the HUD. No other mod hotkeys.

For help: [troubleshooting](docs/TROUBLESHOOTING.md) or [issues](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues).
