# Better Vitals 2.2.0

Consolidated release covering the changes since 2.1.2.

### New features
- Dynamic light-blue oxygen gauge replaces stamina while diving, and stays visible during recovery until oxygen is full.
- Refined lung icon, red depletion pulses and blue recovery pulses.
- Fully automatic, plug-and-play operation: removed all dedicated mod keyboard shortcuts (Page Up, Page Down, F12). HUD visibility follows the minimap and focus calibration runs automatically.

### HUD improvements
- Smoother depletion and recovery across health, stamina, focus and oxygen; visual interpolation does not change native values.
- Consistent subtle rounded edges across normal and bonus fills, including the right side of the focus and stamina gauges.
- Stamina and focus icons pulse red throughout depletion, not only when critically low.
- Improved visual consistency and transitions; radar synchronization, loading safeguards, accurate bonus tracking and character-switch handling retained.

### Installer improvements
- Updated HUD preview with the in-game bar design, icons, transparent background and aligned labels.
- Automatic detection of existing installations; version changelog on upgrade, GitHub support links on fresh installation.
- Integrated uninstall option for existing installations, with confirmation and backup of owned files.
- Official Better Vitals application icon; bilingual graphical installer and automatic updates retained.

### Download package
- Extract the Setup ZIP: just **Better Vitals Setup.exe** and a **Resources** folder at the top level. Keep both together.
- The separate Windows ZIP and SHA-256 files are for the existing automatic update mechanism and integrity verification.

### Installation
Close the game and launcher, extract the complete Setup ZIP, run the installer and select the folder containing ViceHook.dll. Keep the minimap enabled and turn off native Player Vitals in the game's interface settings.
Existing settings and calibration are preserved. No mod keyboard shortcuts are required.

**Security notice:** The installer is unsigned. Microsoft's review of the previous installer remains pending. If your antivirus reports a threat, do not run the file or disable your protection; report the detection on GitHub.

Automated Windows build and package checks are not a substitute for in-game compatibility testing.
