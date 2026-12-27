# Contributing to GTA VI Better Vitals

Contributions are welcome! Bug fixes, performance improvements, better visibility detection, compatibility, accessibility and documentation are all useful.

1. Fork the repository and create a focused branch.
2. Build and test locally. Keep changes small, avoid modifying game files or proprietary assets, and do not add diagnostics or polling to release builds without a clear need.
3. Open a pull request describing the change, how it was tested and any known limitations. Include screenshots or short recordings for HUD changes and benchmark methodology for performance claims.

## Build & test
Use Rust and a Windows x64 MSVC toolchain with the supported ViceHook runtime. The exact published source is available at the [v2.1.0 tag](https://github.com/SalimLabz/GTA-VI-Better-Vitals/tree/v2.1.0). Create your development branch from this release if working on the current plugin.

```sh
cargo test
rustup target add x86_64-pc-windows-msvc
cargo build --release --target x86_64-pc-windows-msvc
```

The Windows output is `target/x86_64-pc-windows-msvc/release/better_vitals.dll`. The shipped copy is named `payload/BetterVitals.asi`; keep the original assets under `payload/BetterVitals/`. The published packaging workflow also compiles the independent Windows HUD renderer and graphical installer, generates the manifest, and runs Windows installation tests. Do not reuse the official manifest with modified binaries. Do not mix Lua and Rust editions.

- `src/core.rs`: pure gauge/animation state, unit tests.
- `src/hook.rs`: ViceHook ABI, native sampling, rendering and audio.
- `src/ui.rs`: build-guarded read-only UI detector.
- `source-assets/`: original texture generation helpers.
- `tools/`: offline preview generation.
- `Manage-Better-Vitals.ps1`: common Windows install/update/uninstall manager.

## Report bugs
[Open an issue](https://github.com/SalimLabz/GTA-VI-Better-Vitals/issues/new/choose) with your version, launcher, game build and reliable steps to reproduce. Describe expected and actual behavior. Relevant log excerpts and recordings help; redact personal paths and never upload proprietary game files.

By contributing, you agree your contribution is licensed under the repository's GPL-3.0 license (original separately licensed audio remains credited).
