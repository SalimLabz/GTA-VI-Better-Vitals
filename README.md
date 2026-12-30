<div align="center">

# GTA VI Better Vitals

[![Download latest release](https://img.shields.io/badge/DOWNLOAD-2.2.0%20STABLE-D9B3F5?style=for-the-badge&logo=github&logoColor=252137)](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/download/v2.2.0/GTA-VI-Better-Vitals-2.2.0-Setup.zip)
[![Windows x64](https://img.shields.io/badge/Windows-x64-91DCC8?style=for-the-badge)](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/latest)
[![Rust](https://img.shields.io/badge/Rust-native-E5A8BD?style=for-the-badge&logo=rust&logoColor=252137)](https://github.com/SalimLabz/GTA-VI-Better-Vitals/tree/v2.2.0)

[**Latest release**](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/latest) · [Installation](#installation) · [Automatic updates](#automatic-updates) · [Changelog](CHANGELOG.md) · [Report a bug](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose)

</div>

**Better Vitals brings health, stamina and focus together beneath the minimap** in a compact, responsive Story Mode HUD. While diving, a light-blue oxygen gauge automatically replaces stamina and stays until your oxygen has fully recovered. It also features a separate armor gauge, adaptive bonus indicators, adrenaline feedback and an optional critical-health heartbeat.

Version **2.2.0** consolidates the improvements since 2.1.2. It is designed to be plug and play: no dedicated keyboard shortcuts, manual calibration or HUD toggle.

## What's new in 2.2.0

| Feature | What changed |
|---|---|
| **Dynamic oxygen** | A refined lung icon and light-blue gauge replace stamina underwater; stamina returns only after oxygen fully recovers. |
| **Fluid animations** | Smooth depletion and refill for every vital, with consistent subtle rounded ends on normal and bonus fills. |
| **Color feedback** | Stamina, focus and oxygen icons flash red throughout depletion; recovery uses the gauge color. |
| **Plug and play** | No dedicated mod keyboard shortcuts. Native stats and focus are tracked automatically; HUD follows the actual minimap. |
| **Native-aware HUD** | Accurate health bonuses, character-specific vitals, separate armor, gold adrenaline feedback, loading and menu protection. |
| **Improved installer** | Updated HUD preview, bilingual interface, upgrade changelog, support links on fresh install, integrated uninstall and BV app icon. |
| **Simplified download** | The extracted Setup ZIP contains only the executable and Resources directory. |

The weapon and item wheel remains an intentional visibility exception. The earlier HUD illustration below shows the palette and radar synchronization (2.1 design).

<img src="media/v2.1/vitals.webp" width="100%" alt="Earlier illustrative 2.1 HUD design, showing normal and bonus fills and radar visibility">

[Read the complete 2.2.0 changelog](CHANGELOG.md#220--stable).

## Installation

<img src="media/v2.1/setup.webp" width="100%" alt="Illustrative 2.1.0 graphical installer showing detected ViceHook destination and backup notice">

**Requirements:** Windows x64, ViceHook 0.18.0+, supported game build 1.0.2.1 (UI signature b99f876b). VODKA is gameplay-tested; other compatible ViceHook launcher locations can be selected, but are not gameplay-verified.

1. Close the game and its launcher.
2. [**Download Better Vitals 2.2.0 for Windows**](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/download/v2.2.0/GTA-VI-Better-Vitals-2.2.0-Setup.zip).
3. Extract the **entire Setup ZIP** into one folder. Keep `Better Vitals Setup.exe` and `Resources` together.
4. Open **Better Vitals Setup.exe**, choose the detected installation or browse to the folder containing `ViceHook.dll`, then click **Install** or **Update**. The installer also offers **Uninstall** when it detects Better Vitals.
5. Start Story Mode.

The installer supports **English and French**, animated page transitions and real installation progress. Existing settings and calibrations are retained and recognized older files are backed up. No configuration is required for radar tracking, automatic updates, or focus tracking. Upgrades show the installed version's changelog; fresh installations show support links.

> [!IMPORTANT]
> In the game, go to **Settings → Interface → Player / Vehicle Status → Player Vitals: Off (None)** to prevent duplicate bars. **Keep the minimap enabled.**

[Detailed installation guide](INSTALLATION.md) · [Troubleshooting](docs/TROUBLESHOOTING.md)

## Automatic updates

<img src="media/v2.1/updates.webp" width="100%" alt="Three-stage auto-update process and illustrative Better Vitals updated successfully notification">

From 2.1.0 onward, updating is automatic:

1. **When you launch the game:** Better Vitals checks for a newer stable release on its official GitHub repository. If one is available, it downloads and verifies the archive and its payload with SHA-256.
2. **When you close the game:** the updater waits until the game and HUD helpers have exited and files are unlocked. It preserves your settings and calibration, backs up the old installation and applies the verified update. It never interrupts gameplay to replace files.
3. **On your next launch:** the new version loads, and an English confirmation appears in-game once the HUD can display it: **Better Vitals updated successfully**, with the previous and new version numbers in bold and a small arrow, for example **v2.1.2 → v2.2.0**.

There is nothing to click or configure. If verification or installation fails, the updater skips the update or restores the previous files; temporary file-lock failures may be retried after rollback is verified.

> **Upgrading from 2.0.0?** Install 2.2.0 manually once using the new setup, because 2.0.0 did not include automatic updates. Earlier development builds numbered higher than 2.2.0 will not automatically downgrade; contact support for migration guidance.

Update log: `%LOCALAPPDATA%\GTA VI Better Vitals\auto-update.log`.

## In-game gallery

The following genuine gameplay recordings are from the **previous 2.0.0 release**. They demonstrate the core HUD placement and feedback. The earlier 2.1 diagrams above illustrate the palette and visibility behavior; they are not recorded gameplay.

<img src="media/gameplay-v2/free-roam.jpg" alt="Actual Better Vitals 2.0 gameplay — HUD beneath minimap during free roam" width="100%">

| Armor in combat | Adrenaline activation |
|---|---|
| ![Actual gameplay — armor strip, v2.0](media/gameplay-v2/armor-damage-hq.webp) | ![Actual gameplay — adrenaline transition, v2.0](media/gameplay-v2/adrenaline-on-hq.webp) |

[Full HUD gallery — gameplay and animated state previews](docs/GALLERY.md) · [Heartbeat audio preview](media/heartbeat-preview.mp3?raw=true)

## Controls and maintenance

**No dedicated keyboard shortcuts.** Better Vitals starts automatically and follows gameplay and the minimap. Focus tracking is automatic. No manual activation or calibration is required.

For repair, manual update or uninstall, close the game and launcher and open the official setup again. Uninstall backs up and removes recognized Better Vitals files only; re-enable native Player Vitals afterward if needed.

## Performance and verification

Better Vitals uses a native Rust plugin and an independent HUD renderer; no DirectX hook is required for radar detection. It avoids unnecessary capture and redraw work during ordinary gameplay, and interpolates gauge fills for smoother visual transitions. The Windows build includes automated Rust, renderer, installer, migration and archive integrity checks; these are not a guarantee of FPS or compatibility on every PC. Focus boost expiry is inferred rather than read from a confirmed native expiry event.

**Security notice:** The installer is unsigned. Microsoft’s review of the previous installer remains pending. If your antivirus reports a threat, do not run it or disable protection; report the detection on GitHub.

## Developers & community

Found a bug? [Open an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose) with your version, launcher/build, a short description, reproduction steps and relevant log excerpts. Please redact personal paths.

[Source for the published 2.2.0 release](https://github.com/SalimLabz/GTA-VI-Better-Vitals/tree/v2.2.0) · [Contributing](CONTRIBUTING.md) · [GPL-3.0](LICENSE.txt)

## Credits

SalimLabz · Heartbeat recording by Benboncan ([CC BY 3.0](AUDIO-CREDITS.txt)) · [ViceHook](https://github.com/0x000NULL/vicehook).

Unofficial fan-made Story Mode mod. Not affiliated with Rockstar Games or Take-Two. No game files are distributed.
