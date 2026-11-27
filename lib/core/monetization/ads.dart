import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'purchases.dart';

class WorkAds {
  static const testEnabled = bool.fromEnvironment('WHT_TEST_ADS');
  static const productionUnit = String.fromEnvironment('WHT_REWARDED_AD_UNIT');
  static const testUnit = 'ca-app-pub-3940256099942544/5224354917';
  static bool get _android =>
      !const bool.fromEnvironment('WHT_INTERNAL_TESTING') &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  static bool _configured(String unit) =>
      RegExp(r'^ca-app-pub-[0-9]{16}/[0-9]{10}$').hasMatch(unit) &&
      !unit.startsWith('ca-app-pub-3940256099942544/');

  static bool get enabled =>
      _android && (kReleaseMode ? _configured(productionUnit) : testEnabled);

  static String? bannerUnit({required bool history}) {
    if (!_android) return null;
    if (!kReleaseMode) {
      return testEnabled ? 'ca-app-pub-3940256099942544/9214589741' : null;
    }
    final unit = history
        ? const String.fromEnvironment('WHT_HISTORY_BANNER')
        : const String.fromEnvironment('WHT_HOME_BANNER');
    return _configured(unit) ? unit : null;
  }

  static String? _placement(String release, String test) {
    if (!_android) return null;
    if (!kReleaseMode) return testEnabled ? test : null;
    return _configured(release) ? release : null;
  }

  static String? get reportNativeUnit => _placement(
    const String.fromEnvironment('WHT_REPORT_NATIVE'),
    'ca-app-pub-3940256099942544/2247696110',
  );

  static String? get sessionInterstitialUnit => _placement(
    const String.fromEnvironment('WHT_SESSION_INTERSTITIAL'),
    'ca-app-pub-3940256099942544/1033173712',
  );

  static bool get hasAny =>
      enabled ||
      bannerUnit(history: false) != null ||
      bannerUnit(history: true) != null ||
      reportNativeUnit != null ||
      sessionInterstitialUnit != null;

  bool _ready = false;
  bool _busy = false;
  Future<bool>? _preparing;

  final _uptime = Stopwatch()..start();
  final _frequency = InterstitialFrequency();
  InterstitialAd? _interstitial;
  Duration? _loadedAt;
  bool _loadingInterstitial = false;

  bool get _allowsAd =>
      !purchases.premium && !purchases.busy && !purchases.initializing;

  void completedWorkAction() {
    if (sessionInterstitialUnit == null) return;
    _frequency.completedActions++;
    unawaited(_loadInterstitial());
  }

  Future<void> _loadInterstitial() async {
    final unit = sessionInterstitialUnit;
    if (unit == null ||
        !_ready ||
        _loadingInterstitial ||
        _interstitial != null ||
        !_allowsAd ||
        !_frequency.allowed(_uptime.elapsed)) {
      return;
    }
    _loadingInterstitial = true;
    try {
      if (!await ConsentInformation.instance.canRequestAds() || !_allowsAd) {
        _loadingInterstitial = false;
        return;
      }
      await InterstitialAd.load(
        adUnitId: unit,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            _loadingInterstitial = false;
            if (!_allowsAd) {
              unawaited(ad.dispose());
              return;
            }
            _interstitial = ad;
            _loadedAt = _uptime.elapsed;
          },
          onAdFailedToLoad: (_) => _loadingInterstitial = false,
        ),
      );
    } catch (_) {
      _loadingInterstitial = false;
    }
  }

  Future<void> showReportTransition({required bool Function() mayShow}) async {
    final ad = _interstitial;
    if (ad == null ||
        _busy ||
        !_allowsAd ||
        !mayShow() ||
        !_frequency.allowed(_uptime.elapsed)) {
      return;
    }
    _interstitial = null;
    final age = _uptime.elapsed - (_loadedAt ?? Duration.zero);
    if (age > const Duration(minutes: 20)) {
      await ad.dispose();
      return;
    }
    _busy = true;
    final closed = Completer<void>();
    void finish() {
      if (!closed.isCompleted) closed.complete();
    }

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _frequency.shown(_uptime.elapsed),
      onAdDismissedFullScreenContent: (_) => finish(),
      onAdFailedToShowFullScreenContent: (_, _) => finish(),
    );
    try {
      if (_allowsAd &&
          mayShow() &&
          await ConsentInformation.instance.canRequestAds() &&
          _allowsAd &&
          mayShow()) {
        await ad.show();
        await closed.future.timeout(const Duration(minutes: 5));
      }
    } catch (_) {
      // The report remains available when the ad cannot be shown.
    } finally {
      await ad.dispose();
      _busy = false;
    }
  }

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

  Future<bool> prepare() async {
    if (!hasAny) return false;
    if (!_ready) {
      final attempt = _preparing ??= _prepareOnce();
      try {
        if (!await attempt) return false;
      } finally {
        if (identical(_preparing, attempt)) _preparing = null;
      }
    }
    return ConsentInformation.instance.canRequestAds();
  }

  Future<bool> _prepareOnce() async {
    try {
      if (!await _requestConsent()) return false;
      await MobileAds.instance.initialize();
      return _ready = true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> show({required Future<bool> Function() mayShow}) async {
    if (!enabled || _busy) return false;
    _busy = true;
    try {
      if (!await mayShow() || !await prepare() || !await mayShow()) {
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
    if (!hasAny) return;
    final required = await ConsentInformation.instance
        .getPrivacyOptionsRequirementStatus();
    if (required != PrivacyOptionsRequirementStatus.required) return;
    final done = Completer<void>();
    await ConsentForm.showPrivacyOptionsForm((_) => done.complete());
    await done.future;
  }
}

class InterstitialFrequency {
  int completedActions = 0;
  int _shown = 0;
  Duration? _last;
  bool allowed(Duration now) =>
      completedActions >= 3 &&
      _shown < 3 &&
      (_last == null || now - _last! >= const Duration(seconds: 180));

  void shown(Duration now) {
    _shown++;
    _last = now;
  }
}

final workAds = WorkAds();
