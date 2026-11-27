import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class ExportAds {
  static const testEnabled = bool.fromEnvironment('WHT_TEST_ADS');
  static const productionUnit = String.fromEnvironment('WHT_REWARDED_AD_UNIT');
  static const testUnit = 'ca-app-pub-3940256099942544/5224354917';
  static bool get enabled =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      (kReleaseMode ? productionUnit.isNotEmpty : testEnabled);

  bool _ready = false;
  bool _busy = false;

  Future<bool> _requestConsent() async {
    final decision = Completer<bool>();
    Future<void> finish() async {
      try {
        if (!decision.isCompleted) {
          decision.complete(await ConsentInformation.instance.canRequestAds());
        }
      } catch (_) {
        if (!decision.isCompleted) decision.complete(false);
      }
    }

    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () => ConsentForm.loadAndShowConsentFormIfRequired(
        (_) => unawaited(finish()),
      ),
      (_) => unawaited(finish()),
    );
    return decision.future.timeout(
      const Duration(minutes: 3),
      onTimeout: () => false,
    );
  }

  Future<bool> show({required Future<bool> Function() mayShow}) async {
    if (!enabled || _busy) return false;
    _busy = true;
    try {
      if (!_ready) {
        if (!await _requestConsent()) return false;
        await MobileAds.instance.initialize();
        _ready = true;
      }
      if (!await ConsentInformation.instance.canRequestAds() ||
          !await mayShow()) {
        return false;
      }
      final loaded = Completer<RewardedAd?>();
      var abandoned = false;
      await RewardedAd.load(
        adUnitId: kReleaseMode ? productionUnit : testUnit,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (abandoned) {
              unawaited(ad.dispose());
            } else {
              loaded.complete(ad);
            }
          },
          onAdFailedToLoad: (_) {
            if (!abandoned) loaded.complete(null);
          },
        ),
      );
      final ad = await loaded.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () {
          abandoned = true;
          return null;
        },
      );
      if (ad == null) return false;
      if (!await mayShow()) {
        await ad.dispose();
        return false;
      }
      final dismissed = Completer<bool>();
      var earned = false;
      void finish() {
        if (!dismissed.isCompleted) dismissed.complete(earned);
      }

      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (_) => finish(),
        onAdFailedToShowFullScreenContent: (_, _) => finish(),
      );
      try {
        await ad.show(onUserEarnedReward: (_, _) => earned = true);
        return await dismissed.future;
      } finally {
        await ad.dispose();
      }
    } catch (_) {
      return false;
    } finally {
      _busy = false;
    }
  }

  Future<void> privacyOptions() async {
    if (!enabled) return;
    final required = await ConsentInformation.instance
        .getPrivacyOptionsRequirementStatus();
    if (required != PrivacyOptionsRequirementStatus.required) return;
    final done = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((_) => done.complete());
    await done.future;
  }
}

final exportAds = ExportAds();
