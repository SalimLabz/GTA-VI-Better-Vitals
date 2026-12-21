<div align="center">

<img src="media/banner.png" alt="GTA VI Better Vitals" width="100%">

**Health. Stamina. Focus. All in one HUD.**

![Stable](https://img.shields.io/badge/version-1.3%20Stable-EC82AD?style=flat-square)
![Lua](https://img.shields.io/badge/Lua-ViceLua-8575C4?style=flat-square)
![Platform](https://img.shields.io/badge/platform-Windows-65BFAE?style=flat-square)
![License](https://img.shields.io/badge/license-GPL--3.0-EC82AD?style=flat-square)

**[Download 1.3 Stable](https://github.com/SalimLabz/GTA-VI-Better-Vitals/raw/refs/tags/v1.3/downloads/GTA-VI-Better-Vitals-1.3-Windows.zip)** · [Releases](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases) · [Changelog](CHANGELOG.md)

</div>

A compact Story Mode HUD beneath the minimap, with responsive vitals, subtle animations and optional heartbeat audio.

![Vitals design](media/design.png)

## Features

- Rose health, teal stamina and lavender focus.
- Smooth health damage trail; instant stamina and focus changes.
- Color-coded boosts, subtle notches and pickup flashes.
- Critical health pulse and optional double heartbeat with recovery fade.
- Automatic menu, inspection and supported cinematic detection; visible in the weapon/item wheel.
- Subtle fade-in when returning to gameplay; no startup notifications.

| Boost and recovery | Critical health |
|---|---|
| ![Boost animation](media/boost.gif) | ![Critical health animation](media/critical.gif) |

![Icon feedback — red on depletion, matching gauge colors on recovery](media/icon-feedback.gif)

[Heartbeat preview](media/heartbeat-preview.mp3?raw=true) · [HUD return animation](media/reappear.gif)

## Gameplay

| Free roam | Focus |
|---|---|
| ![Gameplay screenshot](media/gameplay.jpg) | ![Focus screenshot](media/focus.jpg) |
| ![Minimap and HUD close-up](media/radar-gameplay.png) | ![Focus minimap close-up](media/radar-focus.png) |

*Gameplay captures from earlier testing; the close-ups are cropped from the original gameplay recording.*

## Installation

**Requirements:** VODKA with **ViceHook 0.18.0+ and ViceLua API 2** (tested baseline: VODKA 0.8.1, game build b99f876b). Other compatible launchers can be selected manually.

1. Close the game and launcher.
2. Download and extract the ZIP.
3. Run **Install GTA VI Better Vitals.cmd**.
4. Choose your launcher and heartbeat preference. Confirm the destination.
5. Launch Story Mode.

> [!IMPORTANT]
> **Disable the native vitals in the game to avoid duplicate bars.**
>
> Settings → Interface → Player / Vehicle Status → **Player Vitals: Off (None)**.
>
> Keep the minimap enabled.

## Controls

**Page Up** — show or hide Better Vitals manually. Menu detection and calibration run automatically.

## Update or uninstall

Run **Update GTA VI Better Vitals.cmd** to fetch the latest stable GitHub release, or **Uninstall GTA VI Better Vitals.cmd** to remove the mod. Close the game first. Updates retain the heartbeat choice and available calibration data.

[Compatibility and troubleshooting](docs/TROUBLESHOOTING.md)

## Credits

SalimLabz · [GPL-3.0](LICENSE.txt) · Heartbeat recording by Benboncan ([CC BY 3.0](AUDIO-CREDITS.txt)).

Unofficial fan-made Story Mode mod. Not affiliated with Rockstar Games or Take-Two. No game files are distributed.
