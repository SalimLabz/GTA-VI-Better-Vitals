# Troubleshooting

- **No HUD:** check the folder layout and that ViceLua has loaded the mod. Press Page Up. Check the log at `%LOCALAPPDATA%\VODKA\mods\ViceHook.log`.
- **Duplicate bars:** disable the native player vital signs in the game's Interface settings. Do not install both editions simultaneously.
- **Unusual fill / focus:** fill the native gauges fully without a boost and press Page Down. Preserve `store.json` if upgrading.
- **Low FPS:** compare Page Up on/off, then F11 on/off. The memory worker slows down or stops when reads are expensive. Do not assume the mod has zero overhead.
- **HUD visible in a menu/cutscene:** use Page Up; F12 produces a context diagnostic. Run F12 in regular gameplay if the game script thread stops while paused. Include only relevant log lines, with personal paths and identifiers removed.
- **No heartbeat:** Silent edition intentionally disables it. Check `heartbeatEnabled`, volume, audio API availability and that `heartbeat.wav` is next to `main.lua`. The red visual warning persists even without audio.
- **Wrong build:** advanced detection validates its supported image signature and falls back when unavailable.
- **Rollback:** close the game and launcher, merge the previous ZIP's `scripts/vicehud` over the existing installation, and keep `store.json`.

Report the version, edition, compatible build, steps to reproduce, approximate real FPS and relevant redacted log lines. Do not upload game files, personal data or full save folders.
