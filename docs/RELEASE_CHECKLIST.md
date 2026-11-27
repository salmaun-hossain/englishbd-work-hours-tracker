# Release gates

| Gate | State | Evidence or dependency |
| --- | --- | --- |
| 01 Functional implementation | BLOCKED | Outstanding production validation and scope in KNOWN_ISSUES.md |
| 02 Design system | PASSED | Founder delegated the palette. Visual review and large-text/dark host test. |
| 03 Offline | PASSED | Android airplane mode and Wi-Fi off during tracking and recovery |
| 04 Clock in and out | PASSED | Android UI integration, offline clock-out and reboot confirmation |
| 05 Breaks | PASSED | Paid and unpaid test cases and Android persistence |
| 06 Recovery | PASSED | Process force-stop, database reopen and Android reboot |
| 07 Timezones | PASSED | DST and manual candidate unit tests plus an Android timezone switch |
| 08 Earnings | PASSED | Exact fixed-point USD 950 case, mixed currencies and snapshots |
| 09 Overtime | PASSED | Combined thresholds and report-boundary regression tests |
| 10 Database | PASSED | Host migration/transactions plus Android persistence |
| 11 Exports | BLOCKED | Host PDF/CSV and sample rewarded Android CSV save passed. Native PDF/share and production entitlement verification pending. |
| 12 Backup | PASSED | Native picker save/restore and encrypted host tests |
| 13 Ads | BLOCKED | Home banner and interstitial IDs compiled into build 2. Account readiness and live serving unverified. |
| 14 Billing | BLOCKED | Play product activation and purchase option pending |
| 15 Verification | BLOCKED | Endpoint deployment, licensed purchases, restore and revocation pending |
| 16 Independent QA | BLOCKED | Independent reviewer not available |
| 17 Security | BLOCKED | Dependency scan and debug checks complete. Production independent review pending. |
| 18 Privacy | BLOCKED | Support contact supplied. Public policy URL and final Data Safety pending. |
| 19 Assets | PASSED | Icon, feature graphic and 12 actual captures checked locally against Play dimensions and PNG format |
| 20 Signing | BLOCKED | Local internal-test upload key and signed AAB prepared. Registered Console certificate and production bundle pending. |
| 21 Testing | BLOCKED | Account-specific track and tester scope pending |
| 22 Eligibility | BLOCKED | Account-specific Console eligibility pending |
| 23 Authorization | BLOCKED | Account named. Authenticated roles unverified. |
| 24 Critical blockers | BLOCKED | Open release dependencies above |

Official references: [target SDK](https://support.google.com/googleplay/android-developer/answer/11926878), [Billing deadlines](https://developer.android.com/google/play/billing/deprecation-faq), [closed testing](https://support.google.com/googleplay/android-developer/answer/14151465), [16 KB native compatibility](https://developer.android.com/guide/practices/page-sizes), and [Play App Signing](https://developer.android.com/studio/publish/app-signing).
