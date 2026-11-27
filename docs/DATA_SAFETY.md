# Data Safety

Core records, notes, job and pay settings, reminders, and optional local diagnostic counters are processed on-device. Android automatic backup is disabled. The document picker and share sheet run on explicit user action. Advertising and Play Billing libraries are declared in the source. Rewarded advertising requests require configuration and consent. Purchases require Google Play and a configured verifier. The verifier receives a purchase token and an app installation identifier. It does not receive work, earnings or report data.

Google Mobile Ads can collect identifiers, approximate location derived from IP, ad interactions, and diagnostics. Audit the merged production manifest, SDK versions, enabled formats, verification hosting/log retention, data sharing, and collection purposes before submitting the Play declaration. [Google Mobile Ads data disclosure](https://developers.google.com/admob/android/privacy/play-data-disclosure)
