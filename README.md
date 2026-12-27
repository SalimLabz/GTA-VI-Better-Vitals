<div align="center">

<img src="media/v2.1/banner.webp" width="100%" alt="Better Vitals 2.1.0 — Health, Stamina, Focus in one radar-synchronized HUD">

# GTA VI Better Vitals

[![Download latest release](https://img.shields.io/badge/DOWNLOAD-2.1.0%20STABLE-D9B3F5?style=for-the-badge&logo=github&logoColor=252137)](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/download/v2.1.0/GTA-VI-Better-Vitals-2.1.0-Windows.zip)
[![Windows x64](https://img.shields.io/badge/Windows-x64-91DCC8?style=for-the-badge)](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/latest)
[![Rust](https://img.shields.io/badge/Rust-native-E5A8BD?style=for-the-badge&logo=rust&logoColor=252137)](https://github.com/SalimLabz/GTA-VI-Better-Vitals/tree/v2.1.0)

[**Latest release**](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/latest) · [Installation](#installation) · [Automatic updates](#automatic-updates) · [Changelog](CHANGELOG.md) · [Report a bug](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose)

</div>

**Better Vitals brings health, stamina and focus together beneath the minimap** in a compact, responsive Story Mode HUD. It also features a separate armor gauge, adaptive bonus indicators, adrenaline feedback and an optional critical-health heartbeat.

Version **2.1.0** succeeds 2.0.0 with a redesigned Windows installer, automatic updates, visual radar detection, refined artwork and more accurate character-specific vitals.

## What's new in 2.1.0

<img src="media/v2.1/vitals.webp" width="100%" alt="Illustrative comparison of normal and bonus colors, longer notches and radar-following HUD visibility">

| Feature | What changed |
|---|---|
| **Radar synchronization** | Follows the minimap's actual on-screen visibility instead of hiding just because you press a control or enter a dialogue. |
| **Responsive rendering** | Independent click-through renderer keeps visibility responsive even when the game slows down in menus, including vehicle radio. Improved filtering reduces unnecessary flicker. |
| **More accurate vitals** | Health and stamina follow native values and capacity, including skill progression and boosts. Focus tracking uses a rank-derived baseline and observed temporary peaks, with saved character-specific calibration as a fallback. |
| **Character switching** | Refreshes the gauges for the newly active character and clears stale transient bonus, armor, heartbeat and damage indicators. |
| **Refined visual design** | Softer colors, reduced fill opacity, darker surplus fills, extended opposing bonus notches, and corrected full-bonus end caps across all three gauges. |
| **Less redundant work** | Skips unchanged HUD redraws and unnecessary normal-gameplay capture work; staggers optional native queries. |
| **New setup and automatic updates** | Animated bilingual Windows installer and a built-in verified update mechanism. Radar tracking and automatic updates are included, not optional switches. |

The weapon and item wheel remains an intentional exception: Better Vitals stays visible there. Pause, loading and cinematic protections are retained. The HUD still provides smooth health loss, matching recovery pulses, blue armor, gold adrenaline feedback and critical-health warnings.

[Read the complete 2.1.0 changelog](CHANGELOG.md#210--stable).

## Installation

<img src="media/v2.1/setup.webp" width="100%" alt="Illustrative 2.1.0 graphical installer showing detected ViceHook destination and backup notice">

**Requirements:** Windows x64, ViceHook 0.18.0+, supported game build 1.0.2.1 (UI signature b99f876b). VODKA is gameplay-tested; other compatible ViceHook launcher locations can be selected, but are not gameplay-verified.

1. Close the game and its launcher.
2. [**Download Better Vitals 2.1.0 for Windows**](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/download/v2.1.0/GTA-VI-Better-Vitals-2.1.0-Windows.zip).
3. Extract the **entire ZIP** into one folder.
4. Open **Better Vitals Setup.exe**, choose the detected installation or browse to the folder containing `ViceHook.dll`, then click **Install**.
5. Start Story Mode.

The installer supports **English and French**, animated page transitions and real installation progress. Existing settings and calibrations are retained and recognized older files are backed up. No configuration is required for radar tracking or automatic updates.

> [!IMPORTANT]
> In the game, go to **Settings → Interface → Player / Vehicle Status → Player Vitals: Off (None)** to prevent duplicate bars. **Keep the minimap enabled.**

[Detailed installation guide](INSTALLATION.md) · [Troubleshooting](docs/TROUBLESHOOTING.md)

## Automatic updates

<img src="media/v2.1/updates.webp" width="100%" alt="Three-stage auto-update process and illustrative Better Vitals updated successfully notification">

Once 2.1.0 is installed, updating is automatic:

1. **When you launch the game:** Better Vitals checks for a newer stable release on its official GitHub repository. If one is available, it downloads and verifies the archive and its payload with SHA-256.
2. **When you close the game:** the updater waits until the game and HUD helpers have exited and files are unlocked. It preserves your settings and calibration, backs up the old installation and applies the verified update. It never interrupts gameplay to replace files.
3. **On your next launch:** the new version loads, and an English confirmation appears in-game once the HUD can display it: **Better Vitals updated successfully**, with the previous and new version numbers in bold and a small arrow, for example **v2.1.0 → v2.1.1**.

There is nothing to click or configure. The version numbers above are an example, not an announced release. If verification or installation fails, the updater skips the update or restores the previous files; temporary file-lock failures may be retried after rollback is verified.

> **Upgrading from 2.0.0?** Install 2.1.0 manually once using the new setup, because 2.0.0 did not include automatic updates. Anyone who installed an intermediate 2.2.x development build also needs this one-time manual installation due to the consolidated version numbering.

Update log: `%LOCALAPPDATA%\GTA VI Better Vitals\auto-update.log`.

## In-game gallery

The following genuine gameplay recordings are from the **previous 2.0.0 release**. They demonstrate the core HUD placement and feedback. The updated 2.1.0 diagrams above illustrate the new palette and visibility behavior; they are not recorded gameplay.

<img src="media/gameplay-v2/free-roam.jpg" alt="Actual Better Vitals 2.0 gameplay — HUD beneath minimap during free roam" width="100%">

| Armor in combat | Adrenaline activation |
|---|---|
| ![Actual gameplay — armor strip, v2.0](media/gameplay-v2/armor-damage-hq.webp) | ![Actual gameplay — adrenaline transition, v2.0](media/gameplay-v2/adrenaline-on-hq.webp) |

[Full HUD gallery — gameplay and animated state previews](docs/GALLERY.md) · [Heartbeat audio preview](media/heartbeat-preview.mp3?raw=true)

## Controls and maintenance

- **Page Up** — toggle Better Vitals.
- **Page Down** — if needed, confirm visibly full, unboosted native focus for the current character.
- Critical-health heartbeat remains configurable in `BetterVitals/settings.ini` (`heartbeat=0` for silent visual warnings).
- For a manual update or uninstall, close the game and launcher, then use the corresponding maintenance CMD file in the extracted official package. Uninstall backs up and removes recognized Better Vitals files only; re-enable native Player Vitals afterward.

## Performance and verification

2.1.0 uses the native Rust plugin and an independent HUD renderer; no DirectX hook is required for radar detection. It avoids unnecessary capture and redraw work during ordinary gameplay.

The Windows release passed **60 Rust tests**, renderer checks and graphical installer tests, including fresh installation, backup and calibration retention. All **66 payload files** and the published ZIP checksum were verified. These are automated tests, not a guarantee of FPS or compatibility on every PC. Focus boost expiry is inferred rather than read from a confirmed native expiry event.

[Testing and performance details](docs/TESTING.md) · [2.1.0 release build](https://github.com/SalimLabz/GTA-VI-Better-Vitals/actions/runs/52173609809)

## Developers & community

Found a bug? [Open an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose) with your version, launcher/build, a short description, reproduction steps and relevant log excerpts. Please redact personal paths.

[Source for the published 2.1.0 release](https://github.com/SalimLabz/GTA-VI-Better-Vitals/tree/v2.1.0) · [Contributing](CONTRIBUTING.md) · [GPL-3.0](LICENSE.txt)

## Credits

SalimLabz · Heartbeat recording by Benboncan ([CC BY 3.0](AUDIO-CREDITS.txt)) · [ViceHook](https://github.com/0x000NULL/vicehook).

Unofficial fan-made Story Mode mod. Not affiliated with Rockstar Games or Take-Two. No game files are distributed.
