# APP-002 handover

**Decision: NO-GO for production.** Work Hours Tracker 1.0.0+1 builds and runs as an Android development app. The application ID is `com.englishbd.workhourstracker`. Play package availability and publisher eligibility require an authenticated Console check. The US public listing lookup returned HTTP 404 on November 28, 2026.

## App and architecture

The app includes offline clock-in and clock-out, recovery, paid and unpaid breaks, manual editing, job profiles and pay snapshots, calendar and period reports, local CSV and PDF generation, Android document save/share, reminders, backup and restore, regional settings, diagnostics and an integrated Pro paywall. Production entitlement and rewarded access require configured Google services.

Flutter, Material 3, Riverpod and GoRouter drive the UI. SQLite schema 3 stores UTC records and pay snapshots. A Kotlin clock channel supplies Android elapsed time and boot count. Offline reports use exact minor-unit arithmetic and deterministic daily/weekly overtime allocation. The tracking, report, platform, ads and entitlement boundaries can be reconciled with APP-001 once an approved reference is available. No APP-001 changes were made.

The source is in the dedicated local Git repository. No private GitHub remote was available to the connected account. See [architecture](ARCHITECTURE.md), [database schema](DATABASE_SCHEMA.md), and [calculation rules](CALCULATION_RULES.md).

## Build and QA

| Item | Evidence |
| --- | --- |
| APK | `build/verified/work-hours-tracker-1.0.0-debug.apk` |
| Size | 231138670 bytes |
| SHA-256 | `a2f33890e5a8565536f1ebd59bbfca76720e63a4d90118ccd8fb9e3158427726` |
| Signing | Verified Android Debug certificate |
| SDK and ABIs | Minimum 24, target and compile 36. ARM64, ARMv7 and x86-64. |
| Native checks | Debug APK 16 KB archive alignment and ELF LOAD alignment verified |
| Internal AAB | `build/play-upload/work-hours-tracker-1.0.0-internal.aab`, 61522303 bytes, signed by the local APP-002 upload key. SHA-256 `686d2ac1836d20a61030730c982924e48809f231652fbea43d0c944829490b06`. The bundle-derived APK launched and loaded reports on Android API 36. |
| Ads-enabled AAB | `build/play-upload/work-hours-tracker-1.0.0-ads-build-2.aab`, version code 2, 63069718 bytes. SHA-256 `3a301e8ba553cdec6b67dbeba0b7c63b90dc339b900c487b9342c229375d8884`. Signature, manifest, compiled AdMob IDs, 16 KB alignment, and offline startup and Reports verified on API 36. |
| Production candidate | `build/play-upload/work-hours-tracker-1.0.0-ads-build-3.aab`, version code 3, 63071085 bytes. SHA-256 `6198efe738b4a8f4c59e4e239d81385bdff1b8c4885c87f571179e0d4ce10753`. Includes the shared privacy-policy link in Settings. Signature, bundle structure, target SDK 36 and 16 KB alignment verified. |
| Production rollout | Console upload-key matching, public privacy URL, production account checks and live AdMob serving remain pending. |
| Automated QA | 16 Flutter tests, 6 Node verifier tests and 2 API 36 Android integration tests passed. Flutter analyzer clean. |
| Manual QA | Airplane-mode tracking, app force-stop, active shift and paid break after reboot, Android backup/restore, timezone switch, and one successful Android CSV export through an official Google Test Ad exercised. |
| Performance | Scripted debug cold starts were above the proposed two-second threshold. Release-mode startup, Play download size and crash-free rate remain unmeasured. |

See [test evidence](TEST_REPORT.md) and [security findings](SECURITY_REPORT.md). Current APK and backend source checks do not substitute for independent validation.

## Publishing and monetization

- **AdMob**. Google UMP and five initial ad-placement code paths are implemented. Build 2 embeds the supplied Android app ID, Home banner ID and session interstitial ID. Account readiness, app-ads.txt and live serving are unverified.
- **Billing**. Play Billing 9.1.0 and the signed purchase verifier are implemented in source. The product, localized pricing offer, licensed purchases, refunds, restore and verified production deployment are pending.
- **Store assets**. Play icon, adaptive launcher icon and feature graphic are available. Native captures and their dimensions are listed in the [asset inventory](../store-assets/README.md).
- **Privacy**. Product-specific draft and Data Safety notes are ready for release review. Public support is support@englishbd.com. A public policy URL remains pending.
- **Play Console**. No internal, closed or production release is submitted. No public Play URL or verified production monetization exists for this app.

## Maintenance

Keep development and production configurations isolated. Rerun the host, backend and device tests after SDK updates. Update privacy disclosures when advertising or verification behavior changes. Before an authorized upload, obtain the package-specific roles, validate the Play product and consent configuration, protect the upload key through the approved secret store and encrypted recovery process, and record the exact signed artifact. See [release gates](RELEASE_CHECKLIST.md) and [known issues](KNOWN_ISSUES.md).
