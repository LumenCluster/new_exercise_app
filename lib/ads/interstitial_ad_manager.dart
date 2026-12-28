import 'dart:async';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_free_session.dart';
import 'ad_gate.dart';
import 'ad_ids.dart';
import 'ad_logger.dart';
import 'ads_bootstrap.dart';

class InterstitialAdManager {
  InterstitialAdManager._();

  static final instance = InterstitialAdManager._();

  InterstitialAd? _ad;
  bool _isLoading = false;
  bool _isShowing = false;

  Future<void> preload() async {
    if (AdFreeSession.instance.isActive) {
      AdLog.skipped('interstitial', 'ad-free-session');
      return;
    }
    if (AdIds.interstitial.isEmpty) {
      AdLog.skipped('interstitial', 'no-unit-configured');
      return;
    }
    if (_ad != null || _isLoading) return;
    await AdsBootstrap.ensureInitialized();
    _isLoading = true;
    AdLog.requested('interstitial', AdIds.interstitial);
    await InterstitialAd.load(
      adUnitId: AdIds.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _isLoading = false;
          _ad = ad;
          AdLog.loaded('interstitial');
        },
        onAdFailedToLoad: (error) {
          _isLoading = false;
          AdLog.failed('interstitial', error);
        },
      ),
    );
  }

  Future<void> maybeShow({required void Function() onDismissed}) async {
    if (_isShowing) {
      AdLog.skipped('interstitial', 'gate-busy');
      onDismissed();
      return;
    }
    if (AdGate.instance.isBusy) {
      AdLog.skipped('interstitial', 'gate-busy');
      onDismissed();
      return;
    }
    if (!AdGate.instance.canShowFullScreen(interstitial: true)) {
      AdLog.skipped('interstitial', 'cooldown-active');
      onDismissed();
      return;
    }
    final ad = _ad;
    if (ad == null) {
      AdLog.skipped('interstitial', 'not-ready');
      onDismissed();
      return;
    }
    _isShowing = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => AdLog.showed('interstitial'),
      onAdDismissedFullScreenContent: (_) {
        AdLog.dismissed('interstitial');
        _isShowing = false;
        _ad = null;
        ad.dispose();
        onDismissed();
      },
      onAdFailedToShowFullScreenContent: (_, error) {
        AdLog.failedToShow('interstitial', error);
        _isShowing = false;
        _ad = null;
        ad.dispose();
        onDismissed();
      },
    );
    await AdGate.instance.runBusy(
      () async => ad.show(),
      interstitial: true,
    );
  }

  void dispose() {
    _ad?.dispose();
    _ad = null;
  }
}
