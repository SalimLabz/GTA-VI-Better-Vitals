<div align="center">

<img src="media/v2/banner.png" alt="GTA VI Better Vitals 2.0 Stable" width="100%">

**Health. Stamina. Focus. All in one HUD.**

![Stable](https://img.shields.io/badge/version-2.0%20Stable-EC82AD?style=flat-square)
![Rust](https://img.shields.io/badge/Rust-native-8575C4?style=flat-square)
![Windows](https://img.shields.io/badge/platform-Windows%20x64-65BFAE?style=flat-square)
![License](https://img.shields.io/badge/license-GPL--3.0-EC82AD?style=flat-square)

**[Download 2.0 Stable](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/download/v2.0.0/GTA-VI-Better-Vitals-2.0.0-Windows.zip)** · **[Download 2.1.0 Preview](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/tag/v2.1.0)** · [Releases](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases) · [Changelog](CHANGELOG.md) · [Report a bug](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose)

</div>

A compact Story Mode, GTA V inspired HUD beneath the minimap, with responsive vitals, subtle animations and optional heartbeat audio.

## What's new in 2.0

- **Native Rust rewrite:** no Lua runtime required, lower measured script overhead.
- **Sharper vitals:** richer rose, teal and lavender colors; smooth health loss, red loss icons and matching-color recovery pulses.
- **Armor:** separate rounded blue strip, calibrated to actual armor capacity.
- **Adrenaline:** fast gold sweep, synchronized activation and expiry pulses.
- **Boosts:** distinct surplus fill, subtle notches, pickup flash and normal-first refills.
- **Context awareness:** hides in menus, inspection and supported cinematic/dialogue states; stays visible in the weapon/item wheel and during detected phone calls. Subtle opacity reveal.
- **Optional heartbeat:** critical-health double heartbeat and visual warning; choose Silent during setup.
- **Automatic setup:** launcher discovery, safe migration, updates and uninstall. No startup notifications or performance probe.

## In-game footage

<img src="media/gameplay-v2/free-roam.jpg" alt="Better Vitals 2.0 under the minimap during free roam" width="720">

| Armor in combat | Adrenaline activation |
|---|---|
| ![Actual gameplay — armor strip](media/gameplay-v2/armor-damage-hq.webp) | ![Actual gameplay — gold adrenaline transition](media/gameplay-v2/adrenaline-on-hq.webp) |

[Watch all nine gameplay loops](docs/GALLERY.md#in-game-footage--20-stable).

## Animated previews

*Illustrative previews generated from the 2.0 textures and Rust state machine, not in-game footage.*

| Health loss | Health recovery |
|---|---|
| ![Health damage trail with red icon pulse](media/v2/health-loss.gif) | ![Health gain with pink icon pulse](media/v2/health-recovery.gif) |
| **Armor depletion** | **Adrenaline activation** |
| ![Blue armor strip](media/v2/armor.gif) | ![Gold sweep and pulse](media/v2/adrenaline-on.gif) |
| **Bonus pickup** | **Critical health** |
| ![Bonus segments flash](media/v2/bonus-gain.gif) | ![Critical health and visual heartbeat](media/v2/critical-health.gif) |

**[All HUD states — stamina, focus, bonus drain/refill, adrenaline expiry and reveal](docs/GALLERY.md)** · [Heartbeat audio preview](media/heartbeat-preview.mp3?raw=true)

## Performance

Lua 1.3 and the Rust 2.0 test build were compared in-game using 60-second HUD-on captures. On the same coarse work-time metric, Rust measured **0.042 ms vs 0.307 ms per callback (about 86% less)**. The Rust high-resolution measurement was approximately 0.015 ms per callback. These are plugin measurements, not total game frame times. Results vary by system; no guaranteed FPS increase.

[Benchmark details and test coverage](docs/TESTING.md)

## Installation

**Requirements:** **ViceHook 0.18.0+**, supported game build 1.0.2.1 (b99f876b). VODKA is gameplay-tested; other compatible launcher locations can be selected but are not yet gameplay-verified.

1. Close the game and launcher.
2. [Download the Windows ZIP](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases/download/v2.0.0/GTA-VI-Better-Vitals-2.0.0-Windows.zip) and extract all files.
3. Double-click **Install GTA VI Better Vitals.cmd**.
4. Choose the detected launcher (or enter its ViceHook folder), select Heartbeat or Silent, and confirm.
5. Start Story Mode.

> [!IMPORTANT]
> **Disable native vitals to avoid duplicate gauges.**
>
> Settings → Interface → Player / Vehicle Status → **Player Vitals: Off (None)**.
>
> Keep the minimap enabled.

**Page Up** is the only hotkey. Menu detection and calibration are automatic.

## Update & uninstall

| Action | How |
|---|---|
| Update | Close the game and run **Update GTA VI Better Vitals.cmd**. It checks stable GitHub releases, verifies the download and preserves settings. |
| Uninstall | Close the game and run **Uninstall GTA VI Better Vitals.cmd**. It backs up and removes only Better Vitals files. Re-enable Player Vitals in the game's settings. |

Upgrading from Lua 1.x? Download the 2.0 ZIP and use its new installer; it migrates the recognized old files. Keep the extracted 2.0 package together. [Installation details](INSTALLATION.md) · [Troubleshooting](docs/TROUBLESHOOTING.md)

## Developers & community

Found a bug or an unexpected HUD state? Please [open an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose). Include the mod version, launcher/build, a short description, reproduction steps and relevant log lines.

Pull requests are welcome — bug fixes, performance improvements, accessibility, compatibility and documentation. See [Contributing](CONTRIBUTING.md) for the Rust build and testing workflow.

## Credits

SalimLabz · [GPL-3.0](LICENSE.txt) · Heartbeat recording by Benboncan ([CC BY 3.0](AUDIO-CREDITS.txt)) · [ViceHook](https://github.com/0x000NULL/vicehook).

Unofficial fan-made Story Mode mod. Not affiliated with Rockstar Games or Take-Two. No game files are distributed.
