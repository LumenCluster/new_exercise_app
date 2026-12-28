import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'ad_free_session.dart';
import 'ad_gate.dart';
import 'ad_ids.dart';
import 'ad_logger.dart';
import 'ads_bootstrap.dart';

class RewardedAdManager {
  RewardedAdManager._();

  static final instance = RewardedAdManager._();

  RewardedAd? _ad;
  bool _isLoading = false;

  bool get isReady => _ad != null;

  Future<void> preload() async {
    if (AdIds.rewarded.isEmpty) {
      AdLog.skipped('rewarded', 'no-unit-configured');
      return;
    }
    if (_ad != null || _isLoading) return;
    await AdsBootstrap.ensureInitialized();
    _isLoading = true;
    AdLog.requested('rewarded', AdIds.rewarded);
    await RewardedAd.load(
      adUnitId: AdIds.rewarded,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _isLoading = false;
          _ad = ad;
          AdLog.loaded('rewarded');
        },
        onAdFailedToLoad: (error) {
          _isLoading = false;
          AdLog.failed('rewarded', error);
        },
      ),
    );
  }

  Future<bool> show() async {
    if (AdGate.instance.isBusy) {
      AdLog.skipped('rewarded', 'gate-busy');
      return false;
    }
    final ad = _ad;
    if (ad == null) {
      AdLog.skipped('rewarded', 'not-ready');
      return false;
    }
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => AdLog.showed('rewarded'),
      onAdDismissedFullScreenContent: (_) {
        AdLog.dismissed('rewarded');
        _ad = null;
        ad.dispose();
        preload();
      },
      onAdFailedToShowFullScreenContent: (_, error) {
        AdLog.failedToShow('rewarded', error);
        _ad = null;
        ad.dispose();
      },
    );
    await AdGate.instance.runBusy(
      () async {
        await ad.show(
          onUserEarnedReward: (_, reward) async {
            earned = true;
            AdLog.reward('rewarded', reward.amount.toDouble(), reward.type);
            await AdFreeSession.instance.activate();
          },
        );
      },
      interstitial: false,
    );
    return earned;
  }
}
