## Better Vitals 2.1.5 — Test build

- Oxygen is retained after surfacing until fully refilled; native breath progress is sampled throughout recovery. It returns to stamina after a full sample. If the engine resets or stops providing breath values, a bounded visual recovery matches the approximately three-second refill observed in gameplay.
- Light-blue oxygen bar replaces stamina in its original slot, with directional lung pulses and rounded focus end.
- Installer preview uses the supplied artwork with the surrounding dark image mat removed.
- Successful upgrades show the installed version changelog and previous-to-current version; fresh installs and same-version repairs show guidance and GitHub support links instead.
- Existing radar behavior, settings and calibration preserved.

Candidate build: automated tests verify the state machine and installation scenarios; live oxygen recovery remains to be validated.
