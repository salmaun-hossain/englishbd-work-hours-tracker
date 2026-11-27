import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads.dart';
import 'purchases.dart';

class WorkBanner extends StatelessWidget {
  const WorkBanner({super.key, required this.history});
  final bool history;

  @override
  Widget build(BuildContext context) {
    final unit = WorkAds.bannerUnit(history: history);
    if (unit == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: purchases,
      builder: (context, _) {
        if (purchases.premium || purchases.busy || purchases.initializing) {
          return const SizedBox.shrink();
        }
        return LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth.floor();
            if (width < 320) return const SizedBox.shrink();
            return _BannerLoader(
              key: ValueKey((unit, width)),
              unit: unit,
              width: width,
            );
          },
        );
      },
    );
  }
}

class _BannerLoader extends StatefulWidget {
  const _BannerLoader({super.key, required this.unit, required this.width});
  final String unit;
  final int width;

  @override
  State<_BannerLoader> createState() => _BannerLoaderState();
}

class _BannerLoaderState extends State<_BannerLoader> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      if (!await workAds.prepare() ||
          !mounted ||
          purchases.premium ||
          purchases.busy ||
          purchases.initializing) {
        return;
      }
      final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(
        widget.width,
      );
      if (!mounted || purchases.premium || purchases.busy || size == null) {
        return;
      }
      final ad = BannerAd(
        adUnitId: widget.unit,
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, _) {
            if (identical(_ad, ad)) _ad = null;
            unawaited(ad.dispose());
          },
        ),
      );
      _ad = ad;
      await ad.load();
    } catch (_) {
      final ad = _ad;
      _ad = null;
      await ad?.dispose();
    }
  }

  @override
  void dispose() {
    unawaited(_ad?.dispose());
    _ad = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!_loaded || ad == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Column(
        children: [
          Text('Advertisement', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 8),
          SizedBox(
            width: ad.size.width.toDouble(),
            height: ad.size.height.toDouble(),
            child: AdWidget(ad: ad),
          ),
        ],
      ),
    );
  }
}
