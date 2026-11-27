# APP-002 status

**Verified Android development build · release NO-GO**

| Milestone | Status | Evidence |
| --- | --- | --- |
| WHT-01 | VERIFIED | macOS arm64 14.5, 8 GiB RAM. Flutter 3.50.1, Dart 3.14.0, Zulu 21.0.6, Gradle 9.5.0, SDK 36, NDK 28.2 and CMake 3.22.1. Founder authorized SDK license. The Pixel 6 API 36 Google Play emulator ran and ADB connected. |
| WHT-02 | IMPLEMENTED | PRD and architecture plus 10 public Play competitor listings. |
| WHT-03 | VERIFIED | Founder delegated palette. Material 3 app shell, teal branding, theme settings and dark/large-text tests. |
| WHT-04 | VERIFIED | SQLite schema 3, transactional state transitions, migration test, and Android reopen test. |
| WHT-05 | VERIFIED | Clock-in, live timer, clock-out, process-death recovery and device reboot verified on Android. |
| WHT-06 | VERIFIED | Paid and unpaid breaks, manual create/edit/delete and transition validation. Android process-death recovery preserved an open break. |
| WHT-07 | IMPLEMENTED | Job profiles, rates, currency, archiving and historical pay snapshots. Real Pro entitlement tests pending. |
| WHT-08 | VERIFIED | Exact estimated gross earnings, including the USD 950 test and mixed-currency reporting. |
| WHT-09 | VERIFIED | Combined weekly/daily thresholds, frozen rules and report boundary tests. |
| WHT-10 | PARTIAL | Calendar and reports verified. PDF/CSV generation verified in host tests. Official test-ad reward saved one Android CSV. Native PDF/share and production access pending. |
| WHT-11 | PARTIAL | Native backup and restore verified. Protected backup host tests passed. Notification delivery and selective-import/history work pending. |
| WHT-12 | PARTIAL | UMP, adaptive banners, native report, session interstitial policy and rewarded export code. Build 2 includes the supplied banner and interstitial IDs. app-ads.txt and live readiness pending. |
| WHT-13 | PARTIAL | Billing 9.1.0 dependency and one-time Pro UI. Play product and licensed tester validation pending. |
| WHT-14 | PARTIAL | Play token verification and signed app-bound entitlement source. Live endpoint and scoped Google credentials pending. |
| WHT-15 | PARTIAL | On-device opt-in diagnostics, draft privacy and Data Safety, dependency scans. Public policy and independent review pending. |
| WHT-16 | PARTIAL | 16 Flutter, 6 backend and 2 Android integration tests passed. Android offline, force-stop, reboot, timezone, native backup, offline test-ad failure and a successful Google test-ad CSV export were also exercised. Independent and physical-device QA remain pending. |
| WHT-17 | ASSETS PREPARED | Store icon, launcher, feature graphic, eight phone screenshots, four tablet screenshots and listing draft. |
| WHT-18 | CANDIDATE READY | Signed build 3 validated locally. Store listing and assets saved in the authenticated Play Console. |
| WHT-19 | PARTIAL | Production release form available to the EnglishBD organization account. Founder directed skipping the inactive Internal Testing track. |
| WHT-20 | BLOCKED | Submission, review, public install and production monetization verification pending. |

## Resume

The approved APP-001 reference was unavailable. APP-002 changes are in this dedicated local repository. The connected GitHub account returned a 404 for the proposed repository and has no repository-creation capability. Provision the dedicated private remote through authorized GitHub access.

Run the local checks in README.md before modifying an artifact. The verified APK and checksums are in docs/RELEASE_REPORT.md. Use docs/RELEASE_CHECKLIST.md for the formal release gates. The browser was opened to Play Console and AdMob for founder authentication. The support email is support@englishbd.com. No scoped authenticated Console role, production ad identifiers, billing settings, signed upload credentials or public privacy URL have been verified.


## Google Play Console checkpoint

Created the APP-002 draft in EnglishBD’s organization account and saved the en-US listing, its icon and feature graphic, eight phone screenshots, and four tablet screenshots in each of two tablet groups. Saved Productivity, support contact, ads, Advertising ID, sign-in details, audience (18+), government, financial and health declarations. Play completed the content rating questionnaire. The Data safety draft is filled and awaiting the app-specific public privacy-policy URL.

Play accepted ads-enabled build 2 in the Internal Testing draft. The track remains inactive with no testers selected. Play did not confirm a rollout after the publish action. No public submission was made.

## Direct Production checkpoint

The founder selected the Production track and asked to skip Internal Testing rollout. Play accepted signed build 3 in Production and saved release 1.0.0 (3) and worldwide targeting (178 entries including Rest of World) in Publishing overview. No changes were submitted for review. Build 3 adds the shared privacy-policy link under Settings → Privacy. Flutter analysis and all 16 host tests passed. On the Android API 36 emulator, tapping the link dispatched the expected HTTPS URL to Chrome. Bundle validation confirmed target SDK 36 and 16 KB alignment.

The Work Hours Tracker section is ready for review in [EnglishBD PR #67](https://github.com/salmaun-hossain/englishbd/pull/67). The public page still needs deployment before the Play privacy declaration and Data safety submission. Independent release validation remains pending. Play saved englishbd.com as the store contact website. Its public app-ads.txt already lists the APP-002 AdMob publisher.
