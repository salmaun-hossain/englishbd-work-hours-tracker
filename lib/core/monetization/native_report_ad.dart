import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads.dart';
import 'purchases.dart';

class NativeReportAd extends StatelessWidget {
  const NativeReportAd({super.key});

  @override
  Widget build(BuildContext context) {
    final unit = WorkAds.reportNativeUnit;
    if (unit == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: purchases,
      builder: (context, _) {
        if (purchases.premium || purchases.initializing || purchases.busy) {
          return const SizedBox.shrink();
        }
        return LayoutBuilder(
          builder: (context, box) => box.maxWidth < 320
              ? const SizedBox.shrink()
              : _NativePlacement(unit: unit),
        );
      },
    );
  }
}

class _NativePlacement extends StatefulWidget {
  const _NativePlacement({required this.unit});
  final String unit;

  @override
  State<_NativePlacement> createState() => _NativePlacementState();
}

class _NativePlacementState extends State<_NativePlacement> {
  NativeAd? _ad;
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
          purchases.initializing ||
          purchases.busy) {
        return;
      }
      final ad = NativeAd(
        adUnitId: widget.unit,
        request: const AdRequest(),
        nativeTemplateStyle: NativeTemplateStyle(
          templateType: TemplateType.small,
        ),
        listener: NativeAdListener(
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
          SizedBox(height: 110, child: AdWidget(ad: ad)),
        ],
      ),
    );
  }
}
