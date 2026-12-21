# Troubleshooting

- **Duplicate bars:** Settings → Interface → Player / Vehicle Status → Player Vitals: Off (None). Keep the radar enabled.
- **No HUD:** check that ViceHook and ViceLua are loaded, then press Page Up once.
- **Wrong focus capacity:** existing calibration is reused; a fresh installation starts at the observed standard capacity (10). The game does not expose a verified normal focus maximum, so unusual capacities and starting with a boost may require further gameplay observation. Health and stamina use reported native maxima.
- **Menu visibility:** advanced memory checks activate automatically on compatible builds. Unsupported signatures or severe read stalls use native and clock fallbacks. Some contexts may remain unrecognized.
- **No heartbeat:** rerun the installer and choose Heartbeat enabled. Audio availability depends on ViceLua.
- **Update failure:** keep the existing installation. Check your internet connection and the [Releases page](https://github.com/SalimLabz/GTA-VI-Better-Vitals/releases). The updater downloads only the named package for the latest stable tag.
- **Other launchers:** custom selection requires a working ViceLua API 2 scripts directory; compatibility is not guaranteed.

Use in Story Mode only. Backups are retained outside the active scripts directory.
