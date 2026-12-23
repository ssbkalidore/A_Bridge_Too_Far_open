# Exports

Built executables go here and are not committed (see `.gitignore`).
Export presets live in `export_presets.cfg`:

* `Linux ARM64 (Pi 500)` -> `exports/linux_arm64/abtf.arm64`
* `Linux x86_64 (desktop)` -> `exports/linux_x86_64/abtf.x86_64` (release packages: `tools/release/package_linux.sh --x86_64-only`)
* `Windows x86_64` -> `exports/windows_x86_64/abtf.exe` (release zip: `tools/release/package_windows.sh`)

See `docs/BUILD_PI500.md` section 7 for the export command.
