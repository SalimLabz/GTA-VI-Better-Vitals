# HUD gallery — 2.0 Stable

## In-game footage — 2.0 Stable

Recorded in Story Mode with the Rust build. These are trimmed, silent loops taken from actual gameplay, with radar and HUD close-ups. The game's own visuals and language settings are unchanged.

| Free roam | Armor equipped |
|---|---|
| ![Free roam](../media/gameplay-v2/free-roam.jpg) | ![Armor gameplay](../media/gameplay-v2/armor-gameplay.jpg) |

| State | Actual gameplay |
|---|---|
| Sprinting and stamina recovery | ![Stamina feedback](../media/gameplay-v2/stamina-hq.webp) |
| Focus depletion and recovery | ![Focus feedback](../media/gameplay-v2/focus-hq.webp) |
| Armor taking damage | ![Armor depletion](../media/gameplay-v2/armor-damage-hq.webp) |
| Health recovery after consuming an item | ![Health recovery](../media/gameplay-v2/health-recovery-hq.webp) |
| Consumable bonus and surplus feedback | ![Bonus pickup](../media/gameplay-v2/boost-pickup-hq.webp) |
| Adrenaline activation | ![Gold sweep and pulse](../media/gameplay-v2/adrenaline-on-hq.webp) |
| Adrenaline active and wearing off | ![Adrenaline duration](../media/gameplay-v2/adrenaline-duration-hq.webp) |
| Adrenaline expiry — close-up | ![Return to normal colors](../media/gameplay-v2/adrenaline-off-hq.webp) |
| HUD hiding on pause | ![Pause menu](../media/gameplay-v2/pause-hide-hq.webp) |

![Golden vitals during adrenaline](../media/gameplay-v2/adrenaline-gameplay.jpg)

## Animated HUD state illustrations

These independently looping illustrations are rendered using the shipped textures and Rust state logic. They are not gameplay footage; they isolate each visual effect for easier viewing.

| State | Preview |
|---|---|
| Normal vitals | ![Normal](../media/v2/normal.png) |
| Health loss — smooth fill + damage trail and red heart | ![Health loss](../media/v2/health-loss.gif) |
| Health recovery — pink heart feedback | ![Health recovery](../media/v2/health-recovery.gif) |
| Stamina drain — immediate fill and red icon | ![Stamina loss](../media/v2/stamina-drain.gif) |
| Stamina recovery — teal icon | ![Stamina recovery](../media/v2/stamina-recovery.gif) |
| Focus drain — immediate fill and red icon | ![Focus loss](../media/v2/focus-drain.gif) |
| Focus recovery — lavender icon | ![Focus recovery](../media/v2/focus-recovery.gif) |
| Boost acquisition — surplus flash | ![Bonus gain](../media/v2/bonus-gain.gif) |
| Boost depletion — monotonic drain through the notch | ![Bonus drain](../media/v2/bonus-drain.gif) |
| Boost refill — normal first, then surplus | ![Bonus refill](../media/v2/bonus-refill.gif) |
| Critical health — red pulse, optional heartbeat | ![Critical health](../media/v2/critical-health.gif) |
| Armor equip, depletion and fade | ![Armor](../media/v2/armor.gif) |
| Adrenaline activation — left-to-right gold sweep and pulses | ![Adrenaline on](../media/v2/adrenaline-on.gif) |
| Adrenaline expiry — normal palette and brief pulses | ![Adrenaline off](../media/v2/adrenaline-off.gif) |
| HUD hide and subtle reveal | ![HUD reveal](../media/v2/hud-reveal.gif) |

[Listen to heartbeat audio](../media/heartbeat-preview.mp3?raw=true).

## Earlier gameplay captures (1.x)

Retained for reference; these show the previous Lua edition, not the current 2.0 appearance.

| Free roam | Focus |
|---|---|
| ![Gameplay](../media/gameplay.jpg) | ![Focus](../media/focus.jpg) |
| ![Minimap close-up](../media/radar-gameplay.png) | ![Focus close-up](../media/radar-focus.png) |

[Back to README](../README.md)
