## GTA VI Better Vitals 2.0 — Stable

Native Rust rewrite with lower measured callback overhead, improved HUD contrast, separate blue armor, gold adrenaline sweep and pulses, and corrected phone-call visibility. The existing boost, damage, icon feedback, fading and optional heartbeat features are retained.

### Setup
Extract the Windows ZIP and run **Install GTA VI Better Vitals.cmd**. Choose your launcher and Heartbeat or Silent. Update and uninstall utilities are included.

> [!IMPORTANT]
> Settings → Interface → Player / Vehicle Status → **Player Vitals: Off (None)**. Keep the minimap enabled.

Lua 1.3 and Rust were tested in-game: the Rust build measured about 86% less callback work on the comparable coarse timer; 18 Rust regression tests passed. VODKA gameplay validation completed. Performance varies by system.

[Full README and previews](https://github.com/SalimLabz/GTA-VI-Better-Vitals) · [Changelog](https://github.com/SalimLabz/GTA-VI-Better-Vitals/blob/main/CHANGELOG.md) · [Report a bug](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose)
