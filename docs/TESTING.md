# Validation

The repository contains runnable Lua simulation suites for fallback and HD rendering. From the repository root, use Lua 5.3+ (or TeX Lua):

```sh
lua tests/test.lua
lua tests/test_hd.lua
```

They exercise calibration, texture loading, geometry, critical state, animation, temporary bonus continuity, menu detection, inspection latching, diagnostic controls, memory read safeguards and audio error handling. The 1.2 suites additionally cover opacity restoration and interruption. Simulated tests are not a benchmark of actual game FPS or proof of coverage of every real menu.

The previous release is retained as a complete ZIP with the corresponding code and tests. Its original tests reference its historical folder name; extract into a directory named `ViceHUD-0.6.35` and run the test files from that directory's parent.

The Silent variants change only the default heartbeat switch, retaining the audio asset for easy re-enabling and synchronized red warning logic.
