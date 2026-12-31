# Installation and maintenance — 3.0.1

[Latest release](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/latest) · [Back to README](README.md)

![Illustrative graphical installer preview](media/v2.1/setup.webp)

## Requirements
- Windows 10/11 x64, ViceHook 0.18.0+.
- Story Mode, supported game build 1.0.2.1 / timestamp 1794606036, known UI signature b99f876b.
- The full native renderer requires a compatible VISE HUD callback (SDK ABI 1.10+, baseline VISE 1.2.2). The legacy ViceHook fallback does not guarantee independent pause handling. Earlier releases were gameplay-tested on VODKA; 3.0.1 passed Windows CI and was gameplay-tested by the project owner on Tequila.

## Install
1. Close the game and launcher.
2. [Download the official 3.0.1 Setup ZIP](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/download/v3.0.1/GTA-VI-Better-Vitals-3.0.1-Setup.zip) and extract it completely. Keep `Better Vitals Setup.exe` beside the `Resources` folder. The separate Windows ZIP is for automatic updates.
3. Launch **Better Vitals Setup.exe**. The installer automatically selects a compatible existing location when found. You may browse to the exact mods folder containing `ViceHook.dll`.
4. Click **Install** and wait for confirmation. Existing recognized files are backed up, and settings and calibration are preserved. Native radar tracking and automatic updates are built in.
5. Start Story Mode.

> [!IMPORTANT]
> Settings → Interface → Player / Vehicle Status → **Player Vitals: Off (None)**. Leave the minimap enabled.

## How automatic updates work

![Update workflow and example notification](media/v2.1/updates.webp)

- The mod checks stable official GitHub releases at game launch.
- A newer version is downloaded and verified using SHA-256, including its payload manifest.
- The updater waits until the game has exited and files are unlocked. A backup is made before replacement; settings and calibration are preserved.
- On the next game launch, when the HUD can display it, a rounded purple Better Vitals notification confirms the update, with the BV logo, a green check and a graphical arrow between the old and new version.
- Failed verification cancels the update; attempted replacements use safe rollback, and a temporary lock can trigger a verified retry.

Check `%LOCALAPPDATA%\GTA VI Better Vitals\auto-update.log` if an update fails. No global PowerShell execution-policy changes are necessary.

**2.0.0 and older:** install 3.0.1 manually once; 2.0.0 has no automatic updater. Updated 2.1.x, 2.2.x and 3.0.0 installations can upgrade automatically if their updater is intact. If the old Tequila updater stalls on shutdown, use the new Setup ZIP once; 3.0.1 includes the shutdown fix.

For manual maintenance, reopen `Better Vitals Setup.exe`. Close the game and launcher first.

## Uninstall
Open **Better Vitals Setup.exe**, select the detected installation, choose **Uninstall** and confirm. Only recognized mod files are moved to a sibling `BetterVitals-Backups` folder. Other mods, ViceHook, game saves and settings are not intentionally modified. Re-enable Player Vitals in the game's interface settings if desired.

## Controls
No dedicated keyboard shortcuts or manual calibration. The HUD follows gameplay visibility automatically.
- To disable only the critical-health heartbeat, set `heartbeat=0` in `BetterVitals/settings.ini` with the game closed.

[Help and troubleshooting](docs/TROUBLESHOOTING.md) · [Report an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose)
