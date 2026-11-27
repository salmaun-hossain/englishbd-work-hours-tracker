# AdMob

Initial placements are adaptive Home and Calendar history banners, a labeled native placement below report content, an interstitial at the explicit report transition after a completed shift, and voluntary rewarded access to one timesheet export. Banners and native ads are eligible after completed work and outside active tracking. An interstitial can use a preloaded ad after at least three completed work actions, with at least 180 seconds between presentations and at most three per process session. Tracking commits before the transition and the report opens when an ad is unavailable.

Premium and purchase-in-progress states suppress requests and presentation. Google UMP updates consent before ads are requested. Debug ads are opt-in and use Google's sample IDs. Additional app-open and rewarded interstitial placements remain disabled pending placement validation.

Production app registration, unique verified IDs, app-ads.txt and account readiness remain pending. Run Android consent, denial, poor-network, display, ad-free entitlement, and rewarded-export tests before enabling these placements. [Test ads](https://developers.google.com/admob/flutter/test-ads) and [Native templates](https://developers.google.com/admob/flutter/native/templates).
