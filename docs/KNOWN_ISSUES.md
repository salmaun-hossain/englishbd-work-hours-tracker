# Known issues

- Production AdMob registration and tags, app-ads.txt, Play Billing activation, backend deployment, and real license-tester purchases require authenticated account access.
- App-open and rewarded interstitial formats remain disabled. The current placements are Home and history banners, a labeled native report slot, a limited report-transition interstitial, and voluntary rewarded export. Real consent and ad behavior require configuration-specific device tests.
- An Android reboot discards the prior monotonic clock reference. Clock-out after reboot asks the user to confirm device time. Same-boot clock changes can be corrected using the saved elapsed-uptime reference.
- PDF output uses built-in fonts and substitutes unsupported characters. CSV preserves UTF-8 text and records local timestamps with an offset.
- Selective backup import and a backup history screen are outstanding. Backup replacement and protected file creation are implemented.
- Physical-device, low-storage, notification delivery and independent release validation are outstanding.
- Debug startup measurements exceed the proposed two-second target on the Apple Silicon emulator. Production startup and download size remain unmeasured.
- No approved APP-001 reference was accessible. Shared compatibility was designed at module boundaries.
