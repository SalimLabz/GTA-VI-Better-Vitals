# Better Vitals 2.2.3 — Paused HUD renderer test
- VISE 1.2.2 (ABI 1.10+) host HUD callback draws the original HUD artwork separately from gameplay script ticks. Native menu probe runs on the render callback; snapshots older than 250 ms cannot draw.
- Retains continuous 2.2.2 artwork, stats, icons, animation, true bonus tracking, oxygen recovery, setup and automatic update.
- On loaders that do not register the VISE callback, the existing ViceHook renderer remains available (its pause cache limitation is not resolved).
- The host's own overlay/frame-generation mode is not modified. The new VISE canvas path requires supported overlay rendering; in-game verification pending.
