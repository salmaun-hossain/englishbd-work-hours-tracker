# AdMob configuration for APP-002

| Purpose | AdMob ID | Placement |
| --- | --- | --- |
| Android app | `ca-app-pub-7179434912496551~4236605279` | Android manifest metadata |
| Adaptive banner | `ca-app-pub-7179434912496551/7696503985` | Below recent shifts on Home, after completed work and outside active tracking |
| Interstitial | `ca-app-pub-7179434912496551/2812163766` | Optional transition from a saved shift's summary to Reports |

The applied identifiers are in `config/admob.sh`. The Flutter Google Mobile Ads plugin supplies the Android SDK. The banner adapts to the available placement width and has spacing from controls. The interstitial must be preloaded and comes after at least three completed work actions, with a 180-second cooldown and at most three impressions per process. The report opens immediately when no eligible ad is ready. During a display, the report opens after dismissal or display failure.

Google UMP is used before requesting ads. The privacy options entry is in Settings. Debug builds use Google's sample ad units when explicitly enabled. The ads-enabled signed bundle was checked with network access off to avoid live ad traffic from QA. Calendar banners, native ads, rewarded export, and purchases require their own configuration.

Confirm the AdMob account's app readiness and consent messages, and complete Play Console disclosures before publishing. Declare that the ads-enabled build contains ads. Assets and the signed bundle can be used to prepare the authorized Play release. A public privacy-policy URL, Play account verification and acceptance of the upload certificate are separate.

- [Google Mobile Ads SDK setup](https://developers.google.com/admob/android/quick-start)
- [Adaptive banner guide](https://developers.google.com/admob/android/banner)
- [Interstitial guide](https://developers.google.com/admob/android/interstitial)
- [Google UMP for Flutter](https://developers.google.com/admob/flutter/privacy)
- [AdMob policies](https://support.google.com/admob/answer/6128543)

## Play upload

For the ads-enabled candidate, select the `work-hours-tracker-1.0.0-ads-build-2.aab` file, version code 2. Keep the SHA-256 checksum and public upload certificate together with the AAB. Check a testing track before a production rollout. The older internal build with ads disabled is a separate artifact.

- [Prepare a Play release](https://support.google.com/googleplay/android-developer/answer/9859348)
