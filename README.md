# Work Hours Tracker

EnglishBD APP-002 is an Android app for work time, breaks, and estimated gross earnings. Current source is a development build.

Use Flutter 3.50.1, Dart 3.14.0, JDK 21, and Android API 36. Run `flutter pub get`, `flutter analyze` and `flutter test` from the project. With Android tooling installed, run `flutter build apk --debug` and run the integration tests on a device.

See [project status](PROJECT_STATUS.md), [known issues](docs/KNOWN_ISSUES.md), and [release gates](docs/RELEASE_CHECKLIST.md) before distributing binaries.

## Local Android workflow

Use the SDK path shown by `flutter doctor -v` and keep the SDK in a path without spaces when possible. Verify `adb devices -l` before targeting a device. Run `flutter test integration_test -d <device-id>` against a dedicated test device or emulator. The integration suite uses isolated databases.

For AdMob development, add `--dart-define=WHT_TEST_ADS=true` to a debug run for Google's sample units. Run the default debug build for core functionality and offline validation.

Once the release checklist is satisfied, inject the release environment through approved secret storage and run `scripts/build_release.sh`. This prepares signed APK and AAB outputs without submitting either artifact. See [billing verification](backend/purchase-verification/README.md) for the endpoint, public-key and Play role setup.

This workspace keeps toolchains out of Git. The Flutter SDK is in `.toolchain/flutter`, the Android build SDK in `.toolchain/android-build`, and the emulator SDK and image in `.toolchain/android`. The pinned JDK is `.toolchain/jdk/zulu-21.jdk/Contents/Home`. The API 36 test profile is `wht-app002-api36` under `.toolchain/avds`. Use the corresponding Android SDK per command and set `ANDROID_AVD_HOME` to that AVD directory when launching the emulator.

The debug artifact preserved in `build/verified/` was checked separately from the temporary integration and test-ad builds. See [release report](docs/RELEASE_REPORT.md) for its package, byte count, and SHA-256.
