# Test report

Executed November 28, 2026 on Apple Silicon macOS 14.5 with Flutter 3.50.1, Dart 3.14.0, Zulu 21.0.6, Gradle 9.5.0 and Android API 36. The Android emulator was a Pixel 6 profile with a Google Play ARM64 image, 2 GiB guest RAM and software-rendered graphics.

| Verification | Evidence |
| --- | --- |
| Flutter analysis | Clean |
| Flutter host tests | 16 passed. State transitions, paid and unpaid breaks, manual data validation, frozen rates, USD 950 overtime example, combined overtime, mixed currencies, month boundary, DST, SQLite migration, clock discontinuity, encrypted backup, CSV escaping, PDF bytes, ad frequency, and dark/2× text navigation |
| Node verifier | Six tests for state classification, wrong product, grant signature and tamper detection |
| Android integration | Two tests passed for Android uptime and reopening an active database, then the integrated clock-in, unpaid break, clock-out summary and reports workflow |
| Airplane mode | ADB confirmed airplane mode enabled and Wi-Fi off. Active shift and open break survived separate app force-stops. Clock-out saved and reports remained available. |
| Device reboot | Active shift and paid break persisted from boot count 1 to 2. The app requested confirmation of the new phone clock and saved the shift. |
| Android document picker | Saved native backup, checked the version and SHA-256 payload digest, then restored it after saving a recovery copy. The app displayed the restore confirmation. |
| APK verification | Package, version, target/minimum API, debug certificate, archive alignment and ELF alignment inspected. |
| Android timezone and Back | Changed Asia/Dhaka to America/New_York, confirmed the manual-entry timezone label, and verified system Back returned to Home. |
| Notification permission | Core tests ran with Android POST_NOTIFICATIONS denied. Alarm delivery timing remains unverified. |
| Official test ads | With airplane mode on and Wi-Fi off, voluntary rewarded export reported that the ad could not complete and kept the report available. Online, the official Google Test Ad granted a reward, Android saved a valid CSV with three work segments, and a second export needed a fresh reward. |
| Performance observation | Five scripted debug cold starts: 3,105, 2,425, 2,573, 3,047 and 7,890 ms. The last sample followed emulator reboot. These are ADB Activity Manager timings on a development artifact. |

Pending: licensed Play payment/restore/refund/revocation, production-configured UMP and ad formats, entitled native PDF and sharing, physical-device matrix, low storage, scheduled notification delivery, release-mode performance, public install, and independent validation.
