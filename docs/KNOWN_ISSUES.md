# Known issues

- Android device lifecycle and the system document picker require emulator or physical-device validation.
- Same-boot clock changes are detected. Recovery across reboot uses UTC wall time and cannot prove elapsed time if the device clock also changed.
- Job creation and archive UI, personalized reporting preferences, reminders, and paid and ad-supported access remain incomplete.
- PDF and CSV generation exists as local code. User-facing export access depends on entitlement or rewarded-ad integration.
- PDF currently uses built-in fonts and substitutes unsupported characters.
- Production ads, billing, backend verification and crash reporting are pending.
