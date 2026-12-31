# Better Vitals 3.0.1 — Stable

- Fixed bonus-gauge refill moving backward after the notch, preserving the animation phase during brief radar hiding and frame stalls.
- Restored the approved branded update notification, including the version numbers, graphical arrow and green check.
- Fixed Tequila automatic updates by waiting for live game processes to exit while retaining file-lock, checksum and rollback protections.

Validation: 92 Windows Rust tests passed, package and shutdown checks passed, and the project owner validated the fixes in live gameplay on Tequila.

Compatibility: the full native HUD renderer requires a compatible VISE HUD callback; the legacy ViceHook fallback remains available, but independent pause behavior is not guaranteed.
