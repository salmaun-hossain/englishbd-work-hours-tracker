# Play Console internal testing upload

Use the signed internal testing AAB from the Play upload package. It is release-built and uses the APP-002 upload key. AdMob automatic initialization, ads and purchase flows are disabled for this candidate. The production build keeps its separate configuration requirements.

1. Open or create the authorized Play Console app record for `com.englishbd.workhourstracker`. Confirm the upload certificate in Play App Signing if a key is already registered. A first upload requires the founder's approved Play App Signing enrollment choices. If an existing record expects a different certificate, rebuild with that registered key.
2. Under **Test and release → Testing → Internal testing**, create a release and attach the AAB. Enter the included release notes and review the Console's checks before starting the internal rollout.
3. Add authorized testers in the Console. Upload the images under **Grow users → Store presence → Main store listing** and enter the supplied metadata. Confirm how Play categorizes the candidate's bundled SDKs and complete the requested declarations.
4. Use a higher unused version code for a subsequent bundle after uploading this candidate. Production publishing requires the production build, verified AdMob and Play Billing configuration, public privacy policy URL, independent QA and account-specific testing eligibility.

The encrypted PKCS#12 upload keystore and its password file are held locally under the current macOS user's Application Support directory in EnglishBD/APP-002, with owner-only access. Keep independently encrypted backups of the key and password through the approved custody process. The upload ZIP includes only the public certificate and signed artifact.

[Google Play release workflow](https://support.google.com/googleplay/android-developer/answer/9859348)
[Play App Signing](https://developer.android.com/studio/publish/app-signing)
