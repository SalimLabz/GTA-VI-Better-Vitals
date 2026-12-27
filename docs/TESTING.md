# Testing and performance

## 2.1.0 release verification

- 60 Rust unit/regression tests passed on Windows x64 (57 plugin tests and 3 radar reader tests).
- Independent renderer self-test passed: visibility, debounce, alpha and all 60 artwork files.
- Installer compiled and passed bilingual UI self-test, fresh installation and migration, including backup, calibration and preference retention.
- Verified locked-file handling, rollback/retry and the two checksum-verified updater scripts.
- All 66 payload hashes and the published release ZIP SHA-256 were verified.
- The user reported the underlying HUD behavior working on VODKA. The new installer and other launcher/display combinations have not been independently gameplay-validated on all PCs.

[Windows release build](https://github.com/SalimLabz/GTA-VI-Better-Vitals/actions/runs/52173609809). Automated checks do not constitute an FPS benchmark. The following comparison is historical, not a new 2.1.0 result.

## Lua vs Rust

In-game tests were performed using instrumented Lua 1.3 and Rust 2.0 alpha.7 builds (VODKA, ViceHook 0.18.0, game build 1.0.2.1). Each completed HUD-on measurement followed a 10-second warm-up with a 60-second capture.

| HUD active | Lua 1.3 | Rust 2.0 alpha.7 |
|---|---:|---:|
| Script callbacks | 2,134 | 2,193 |
| Average coarse callback work | 0.3065 ms | 0.0424 ms |
| Average callback rate | 35.56/s | 36.55/s |
| P95 callback interval | 46 ms | 32 ms |
| P99 callback interval | 47 ms | 47 ms |

On the comparable coarse timer, Rust measured 86.2% less callback work (~7.2× lower). Rust's separate high-resolution measurement was 0.01517 ms/callback, or 0.5544 ms of measured work per second. Lua did not expose a compatible high-resolution timer in this test.

The Lua HUD-off capture completed; the Rust HUD-off capture did not produce a final result in the supplied log. No HUD-off ratio is claimed. These are single in-game sampling windows, not a standardized FPS benchmark, not total CPU/GPU usage and not a guarantee of zero overhead. Callback frequency is not necessarily rendered FPS. The instrumentation is removed in Stable.

## 2.0.0 stable verification

- 18 pure Rust regression tests passed (boosts, health trail, armor, adrenaline, visibility, phone dialogue exemption).
- Windows x64 optimized release compiled; exact phone-fix build subsequently validated in gameplay on VODKA.
- Installer fixtures on PowerShell tested discovery, invalid inputs, migration, settings preservation, uninstall, simulated checksums and rollback.
- The 2.0.0 public release was retrieved using the actual updater download routine; archive SHA-256, version and every payload checksum passed verification. File replacement on Windows remains covered by fixture tests.
- Other launchers and builds remain unverified in-game.

To help reproduce a bug, share the launcher/version, mod version, game build, context, reproduction steps and relevant ViceHook log excerpts. Remove personal paths before posting. [Open an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose).
