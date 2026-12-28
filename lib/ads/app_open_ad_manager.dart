import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_free_session.dart';
import 'ad_gate.dart';
import 'ad_ids.dart';
import 'ad_logger.dart';
import 'ads_bootstrap.dart';

class AppOpenAdManager with WidgetsBindingObserver {
  AppOpenAdManager._();

  static final instance = AppOpenAdManager._();

  AppOpenAd? _ad;
  bool _isLoading = false;
  bool _isShowing = false;
  DateTime? _loadedAt;
  bool _appStarted = false;
  bool _onboarding = false;

  void setOnboarding(bool value) => _onboarding = value;

  void start() {
    if (_appStarted) return;
    _appStarted = true;
    WidgetsBinding.instance.addObserver(this);
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      loadAndShow(allowOnboarding: false);
    }
  }

  Future<void> loadAndShow({bool allowOnboarding = false}) async {
    if (Platform.isIOS || AdIds.appOpen.isEmpty) {
      AdLog.skipped('app-open', 'no-unit-configured');
      return;
    }
    if (AdFreeSession.instance.isActive) {
      AdLog.skipped('app-open', 'ad-free-session');
      return;
    }
    if (_onboarding && !allowOnboarding) {
      AdLog.skipped('app-open', 'onboarding');
      return;
    }
    if (_ad != null) {
      await show();
      return;
    }
    if (_isLoading) return;

    await AdsBootstrap.ensureInitialized();
    _isLoading = true;
    AdLog.requested('app-open', AdIds.appOpen);
    AppOpenAd.load(
      adUnitId: AdIds.appOpen,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _isLoading = false;
          _ad = ad;
          _loadedAt = DateTime.now();
          AdLog.loaded('app-open');
          show();
        },
        onAdFailedToLoad: (error) {
          _isLoading = false;
          AdLog.failed('app-open', error);
        },
      ),
    );
  }

  Future<void> show() async {
    if (_isShowing) return;
    if (AdGate.instance.isBusy) {
      AdLog.skipped('app-open', 'gate-busy');
      return;
    }
    if (!AdGate.instance.canShowFullScreen(interstitial: false)) {
      AdLog.skipped('app-open', 'cooldown-active');
      return;
    }
    if (_loadedAt != null &&
        DateTime.now().difference(_loadedAt!) > const Duration(hours: 4)) {
      _ad?.dispose();
      _ad = null;
      _loadedAt = null;
      AdLog.skipped('app-open', 'expired');
      return;
    }
    final ad = _ad;
    if (ad == null) return;
    _isShowing = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => AdLog.showed('app-open'),
      onAdDismissedFullScreenContent: (_) {
        AdLog.dismissed('app-open');
        _isShowing = false;
        _ad = null;
        _loadedAt = null;
        ad.dispose();
      },
      onAdFailedToShowFullScreenContent: (_, error) {
        AdLog.failedToShow('app-open', error);
        _isShowing = false;
        _ad = null;
        ad.dispose();
      },
    );
    await AdGate.instance.runBusy(
      () async => ad.show(),
      interstitial: false,
    );
  }
}
