<div align="center">

<img src="media/banner.png" alt="GTA VI Better Vitals — Health. Stamina. Focus." width="100%">

# GTA VI Better Vitals

**A clean, immersive vitals HUD for Story Mode.**

![Stable](https://img.shields.io/badge/version-1.2%20Stable-EC82AD?style=flat-square)
![Lua](https://img.shields.io/badge/Lua-ViceLua-8575C4?style=flat-square)
![Platform](https://img.shields.io/badge/VODKA-0.8.1-65BFAE?style=flat-square)
![License](https://img.shields.io/badge/license-GPL--3.0-EC82AD?style=flat-square)

[Download](#download) · [Features](#features) · [Installation](#installation) · [Changelog](CHANGELOG.md) · [Troubleshooting](docs/TROUBLESHOOTING.md)

</div>

Better Vitals (formerly **ViceHUD**) brings health, stamina and focus together beneath the minimap in a compact, translucent three-color strip. Designed to feel at home in Vice City's atmosphere: dusty rose, sea-glass teal and lavender, with a restrained visual language and no distracting numeric labels.

![Original HUD texture preview](media/design.png)

*Offline preview using the actual mod textures; enlarged for clarity.*

## Download

Choose **one** package. Both editions have identical visual behavior; Silent disables heartbeat playback only.

| Version | Standard · heartbeat enabled | Silent · no heartbeat |
|---|---|---|
| **1.2 — Stable** (recommended) | [Download ZIP](downloads/GTA-VI-Better-Vitals-1.2-Stable.zip?raw=true) | [Download ZIP](downloads/GTA-VI-Better-Vitals-1.2-Stable-Silent.zip?raw=true) |
| **1.0** (previous release) | [Download ZIP](downloads/GTA-VI-Better-Vitals-1.0.zip?raw=true) | [Download ZIP](downloads/GTA-VI-Better-Vitals-1.0-Silent.zip?raw=true) |

The previous public version 1.0 corresponds to ViceHUD 0.6.35. Its original internal name/version are retained. The stable 1.2 corresponds to 0.6.36, with the new branding. Read the [release history](CHANGELOG.md) before downgrading.

## Features

### 01 — Three vitals, one HUD

- 32 custom HD PNG textures, translucent panel and centered icons.
- Health (rose), stamina (teal) and focus (lavender).
- A fixed 299 × 21 px strip at the 1920 × 1080 reference resolution, normalized to the window.
- Calibrated normal capacities, with automatic updates from observed game values.
- No changes to player statistics, savegames or game assets.

### 02 — Responsive gauges and temporary boosts

<img src="media/boost.gif" alt="Animated demonstration of draining and recharging a temporary boost" width="100%">

A darker tint identifies temporary bonus points. Subtle notches separate the normal and bonus portions, without extending the HUD. Newly acquired surplus pulses for 2.7 seconds. On depletion, the fill continues smoothly across the boundary; on recovery, the normal gauge refills first, and the bonus notch moves left as surplus returns. Icons react to losses with a red pulse and to gains in their natural colors.

### 03 — Damage feedback and critical heartbeat

<img src="media/critical.gif" alt="Animated health damage trail and critical warning pulse" width="100%">

Health damage has a short trailing fill inspired by RPG damage feedback. Stamina and focus respond immediately. At 20% normal health or below (while alive), the heart and health fill pulse red with an optional natural double heartbeat. Audio is based on a real recording by Benboncan, processed for clarity in noisy gameplay. When health recovers above the critical threshold, the sound fades out over two seconds.

[Listen to the heartbeat preview (MP3)](media/heartbeat-preview.mp3?raw=true) · [Audio attribution](AUDIO-CREDITS.txt)

Prefer a completely silent experience? Download the Silent edition or set `heartbeatEnabled=false` in `scripts/vicehud/main.lua`. The visual critical warning remains active.

### 04 — Context-aware visibility

The HUD hides in recognized menus, wardrobe screens, collectible inspections and supported cinematic/dialogue states. It remains visible in the weapons and items quick-select wheel. Inspection detection is latched so turning a card over does not immediately restore the HUD; exit confirmation reduces flickering.

<img src="media/reappear.gif" alt="HUD reappearing with a subtle opacity fade" width="100%">

**New in 1.2:** after hiding, the entire strip fades in over 160 ms with an ease-out opacity curve. Its position and dimensions never move. Hiding stays immediate. The animation above is shown in slow motion for clarity.

Detection is heuristic: not every cinematic, third-party menu or unsupported build is guaranteed to be recognized. Page Up is always available as a manual fallback.

## Gameplay gallery

The following are real captures from development testing, not new screenshots of the final 1.2 build.

<table>
<tr><td><img src="media/gameplay.jpg" alt="Gameplay with vitals beneath the minimap"></td><td><img src="media/focus.jpg" alt="Focus and vitals during gameplay testing"></td></tr>
<tr><td align="center">Free-roam development capture</td><td align="center">Focus / combat testing</td></tr>
</table>

[Development screenshots and preview notes](docs/GALLERY.md)

## Installation

### Requirements

- Windows, VODKA 0.8.1 and ViceHook 0.18.0 or later with ViceLua API 2 (tested baseline).
- The advanced memory detector targets build `b99f876b` (Series 1.0.2.1).
- Story Mode only. Do not use in co-op or online play. This project does not distribute the game, launcher or binaries from the game.

1. Close the game and VODKA.
2. Extract **one** download.
3. Copy the complete `scripts/vicehud` folder into:

   ```text
   %LOCALAPPDATA%\VODKA\mods\scripts
   ```

4. Merge and replace files if upgrading. Keep the existing `store.json` so calibration is retained. Do not install two copies under different names.
5. Launch Story Mode. In the native Interface settings, disable the player's native vital signs if you want to avoid duplicate gauges.
6. If needed, calibrate with all three normal gauges full and no active boost.

### Controls

| Key | Action |
|---|---|
| Page Up | Toggle Better Vitals |
| Page Down | Calibrate normal capacities (full focus, no bonus) |
| F11 | Toggle advanced menu detection |
| F12 | Run a context diagnostic |

F9 remains unused by Better Vitals.

### Configuration

Edit the `cfg` block near the top of `scripts/vicehud/main.lua` with the game closed.

| Setting | Default (1.2) | Behavior |
|---|---:|---|
| `heartbeatEnabled` | `true` | Enable heartbeat playback |
| `heartbeatVolume` | `1.00` | Relative playback volume |
| `heartbeatFadeMs` | `2000` | Recovery audio fade duration |
| `criticalHealth` | `0.20` | Critical threshold as fraction of normal health |
| `reappearFadeMs` | `160` | Reappearance duration; 0 disables the fade |
| `hideInspection` | `true` | Collectible inspection detection |
| `hideConversations` | `true` | Dialogue context detection |

## Performance and reliability

Better Vitals uses cached textures and normalized coordinates, samples vitals every 50 ms, and polls inspection/dialogue context every 200 ms. Advanced UI memory reads are bounded and throttled; an exceptionally slow read disables that worker for FPS protection while supported fallback detection remains available. No game-memory writes are performed. The 1.2 reappearance effect adds no memory polling.

Performance depends on the system, active mods and scene. There is no universal FPS guarantee. The maintainer validated the 0.6.36 baseline in game; both current package lineages have simulated regression tests. See [testing](docs/TESTING.md) and [troubleshooting](docs/TROUBLESHOOTING.md).

## Project history

- **1.0** — Continuous inspection state, weapon/item wheel support and anti-flicker behavior (previous ViceHUD 0.6.35).
- **1.2 Stable** — Everything from 1.0 plus a subtle return animation and new identity (previous ViceHUD 0.6.36).

[Read the full changelog →](CHANGELOG.md)

## Credits & license

Created and maintained by **SalimLabz** (original HUD design and gameplay testing), with AI-assisted implementation and documentation. Code and custom HUD textures are GPL-3.0; the modified heartbeat recording is CC BY 3.0, credited to **Benboncan**. Gameplay screenshots and recordings are illustrative user-provided development material and are not licensed as mod assets by this project.

Independent, unofficial fan-made project, not affiliated with or endorsed by Rockstar Games or Take-Two. GTA VI and related trademarks belong to their respective owners. Use with a legally obtained game and compatible environment.

<div align="center">

**Health • Stamina • Focus — at a glance.**

</div>
