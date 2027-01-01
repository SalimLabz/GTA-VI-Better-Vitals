<div align="center">

<img width="960" height="248" alt="image" src="https://github.com/user-attachments/assets/f4cce388-abdf-43d6-9f95-35ca15aeb817" />


[![Download latest release](https://img.shields.io/badge/DOWNLOAD-3.0.1-D9B3F5?style=for-the-badge&logo=github&logoColor=252137)](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/download/v3.0.1/GTA-VI-Better-Vitals-3.0.1-Setup.zip)
[![Windows x64](https://img.shields.io/badge/Windows-x64-91DCC8?style=for-the-badge)](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/latest)
[![Rust](https://img.shields.io/badge/Rust-native-E5A8BD?style=for-the-badge&logo=rust&logoColor=252137)](https://github.com/SalimLabz/GTA-VI-Better-Vitals/tree/v3.0.1)

[**Latest release**](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/latest) · [Installation](#installation) · [Automatic updates](#automatic-updates) · [Changelog](CHANGELOG.md) · [Report a bug](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose)

</div>

**Better Vitals brings health, stamina and focus together beneath the minimap** in a compact, responsive Story Mode HUD. While diving, a light-blue oxygen gauge automatically replaces stamina and stays until your oxygen has fully recovered. It also features a separate armor gauge, adaptive bonus indicators, adrenaline feedback and an optional critical-health heartbeat.

Version **3.0.1** stabilizes the native HUD and visual improvements introduced in 3.0.0. It is designed to be plug and play: no dedicated keyboard shortcuts, manual calibration or HUD toggle.

## What's new in 3.0.1

- Fixed bonus-gauge refill moving backward after the notch, preserving the animation phase during brief radar hiding and frame stalls.
- Restored the approved branded update notification, including the version numbers, graphical arrow and green check.
- Fixed Tequila automatic updates by waiting for live game processes to exit while retaining file-lock, checksum and rollback protections.

### Highlights since 2.2.0

| Feature | What changed |
|---|---|
| **Native HUD** | Reads internal radar and gameplay HUD states directly; VISE native HUD rendering with an independent pause freshness gate. |
| **Dynamic bonuses** | Notches disappear when a reserve is consumed; normal refill reaches the right edge before bonus tint rebuilds inward. |
| **Refined visuals** | Smooth rounded fills and antialiased HUD icons, including warning and bonus variants. |
| **Update notification** | Rounded purple card, official BV logo, bold versions, graphical arrow, green check and slide/fade animation. |
| **Plug and play** | No hotkeys, capture or external HUD process. Oxygen recovery, armor, native bonus tracking and automatic updates retained. |
| **Installer** | Bilingual graphical setup, migration, uninstall and preserved settings. |

The weapon and item wheel remains an intentional visibility exception. The earlier HUD illustration below shows the palette and radar synchronization (2.1 design).

<img src="media/v2.1/vitals.webp" width="100%" alt="Earlier illustrative 2.1 HUD design, showing normal and bonus fills and radar visibility">

[Read the complete 3.0.1 changelog](CHANGELOG.md#301--stable).

## Installation

<img src="media/v2.1/setup.webp" width="100%" alt="Illustrative 2.1.0 graphical installer showing detected ViceHook destination and backup notice">

**Requirements:** Windows x64, compatible ViceHook loader, supported game build 1.0.2.1 (UI signature b99f876b). The full HUD renderer and independent pause protection require a compatible VISE HUD callback (SDK ABI 1.10+, tested baseline VISE 1.2.2). Without VISE, the ViceHook fallback remains available, but pause behavior is not guaranteed.

1. Close the game and its launcher.
2. [**Download Better Vitals 3.0.1 for Windows**](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/download/v3.0.1/GTA-VI-Better-Vitals-3.0.1-Setup.zip).
3. Extract the **entire Setup ZIP** into one folder. Keep `Better Vitals Setup.exe` and `Resources` together.
4. Open **Better Vitals Setup.exe**, choose the detected installation or browse to the folder containing `ViceHook.dll`, then click **Install** or **Update**. The installer also offers **Uninstall** when it detects Better Vitals.
5. Start Story Mode.

The installer supports **English and French**, animated page transitions and real installation progress. Existing settings and calibrations are retained and recognized older files are backed up. No configuration is required for radar tracking, automatic updates, or focus tracking. Upgrades show the installed version's changelog; fresh installations show support links.

> [!IMPORTANT]
> In the game, go to **Settings → Interface → Player / Vehicle Status → Player Vitals: Off (None)** to prevent duplicate bars. **Keep the minimap enabled.**

[Detailed installation guide](INSTALLATION.md) · [Troubleshooting](docs/TROUBLESHOOTING.md)

## Automatic updates

The **Setup ZIP** is the only archive you need to download manually. The separate **Windows ZIP** and SHA-256 files are used by the automatic updater and for integrity verification.

<img src="media/v2.1/updates.webp" width="100%" alt="Three-stage auto-update process and illustrative Better Vitals updated successfully notification">

From 2.1.0 onward, updating is automatic:

1. **When you launch the game:** Better Vitals checks for a newer stable release on its official GitHub repository. If one is available, it downloads and verifies the archive and its payload with SHA-256.
2. **When you close the game:** the updater waits until the game has exited and files are unlocked. It preserves your settings and calibration, backs up the old installation and applies the verified update. It never interrupts gameplay to replace files.
3. **On your next launch:** the new version loads, and a Better Vitals-branded confirmation appears when the HUD can display it, with a green check, the prior and new version and a graphical arrow, for example **v3.0.0 → v3.0.1**.

There is nothing to click or configure. If verification or installation fails, the updater skips the update or restores the previous files; temporary file-lock failures may be retried after rollback is verified.

> **Upgrading from 2.0.0?** Install 3.0.1 manually once using the new setup, because 2.0.0 did not include automatic updates. Earlier development builds numbered higher than 3.0.1 will not automatically downgrade; contact support for migration guidance.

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

Better Vitals uses a native Rust plugin and VISE's in-process HUD callback. Radar detection reads native game HUD state, without screen capture or an external HUD helper. It uploads changed canvas frames and interpolates gauge fills for smoother visual transitions. The 3.0.1 Windows build passed 92 Rust tests, updater shutdown, installer, migration and archive integrity checks. The project owner also validated the HUD and update fixes in live gameplay on Tequila. This does not guarantee FPS or compatibility on every PC. Native bonus panel flags gate the display of confirmed reserves.

**Security notice:** The installer is unsigned. Microsoft’s review of the previous installer remains pending. If your antivirus reports a threat, do not run it or disable protection; report the detection on GitHub.

## Developers & community

Found a bug? [Open an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose) with your version, launcher/build, a short description, reproduction steps and relevant log excerpts. Please redact personal paths.

[Source for the 3.0.1 release](https://github.com/SalimLabz/GTA-VI-Better-Vitals/tree/v3.0.1) · [Contributing](CONTRIBUTING.md) · [GPL-3.0](LICENSE.txt)

## Credits

SalimLabz · Heartbeat recording by Benboncan ([CC BY 3.0](AUDIO-CREDITS.txt)) · [ViceHook](https://github.com/0x000NULL/vicehook) · Native HUD reference: [HUD Manager](https://github.com/pdkomito/hud-manager-gta6) (MIT).

Unofficial fan-made Story Mode mod. Not affiliated with Rockstar Games or Take-Two. No game files are distributed.
