import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_free_session.dart';
import 'ad_ids.dart';
import 'ad_logger.dart';
import 'ads_bootstrap.dart';

class NooraniNativeAd extends StatefulWidget {
  const NooraniNativeAd({super.key});

  @override
  State<NooraniNativeAd> createState() => _NooraniNativeAdState();
}

class _NooraniNativeAdState extends State<NooraniNativeAd>
    with WidgetsBindingObserver {
  NativeAd? _ad;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ad?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      AdLog.skipped('native', 'backgrounded');
    }
  }

  Future<void> _load() async {
    if (!mounted || _loading || _ad != null) return;
    if (AdFreeSession.instance.isActive) {
      AdLog.skipped('native', 'ad-free-session');
      return;
    }
    if (AdIds.native.isEmpty) {
      AdLog.skipped('native', 'no-unit-configured');
      return;
    }
    _loading = true;
    await AdsBootstrap.ensureInitialized();
    AdLog.requested('native', AdIds.native);
    _ad = NativeAd(
      adUnitId: AdIds.native,
      listener: NativeAdListener(
        onAdLoaded: (ad) {
          _loading = false;
          AdLog.loaded('native');
          if (mounted) setState(() {});
        },
        onAdFailedToLoad: (ad, error) {
          _loading = false;
          ad.dispose();
          _ad = null;
          AdLog.failed('native', error);
          if (mounted) setState(() {});
        },
        onAdImpression: (_) => AdLog.showed('native'),
      ),
      request: const AdRequest(),
      factoryId: Platform.isAndroid ? 'noorishNativeAd' : null,
      nativeTemplateStyle: Platform.isAndroid
          ? null
          : NativeTemplateStyle(
              templateType: TemplateType.medium,
              mainBackgroundColor: Colors.white,
              cornerRadius: 16,
            ),
    );
    await _ad!.load();
  }

  @override
  Widget build(BuildContext context) {
    if (_ad == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: SizedBox(
        width: double.infinity,
        // 120dp media + 20dp vertical padding in the native layout; a little
        // extra so the MediaView is never clipped below its 120dp minimum.
        height: 150,
        child: AdWidget(ad: _ad!),
      ),
    );
  }
}
