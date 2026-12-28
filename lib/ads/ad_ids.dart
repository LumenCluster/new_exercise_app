import 'package:flutter/foundation.dart';

class AdIds {
  static const bool _useTestAdsByDefine =
      bool.fromEnvironment('USE_TEST_ADS', defaultValue: false);

  static bool get useTestAds => kDebugMode || _useTestAdsByDefine;

  static const _androidAppId = 'ca-app-pub-4304916624455894~5982728994';
  static const _androidAppOpen = 'ca-app-pub-4304916624455894/9469250698';
  static const _androidBanner = 'ca-app-pub-4304916624455894/6770935163';
  static const _androidInterstitial =
      'ca-app-pub-4304916624455894/3095414034';
  static const _androidNative = 'ca-app-pub-4304916624455894/8435370629';
  static const _androidRewarded = 'ca-app-pub-4304916624455894/8654862479';
  static const _androidRewardedInterstitial =
      'ca-app-pub-4304916624455894/8654862479';

  static const _testAppOpen =
      'ca-app-pub-3940256099942544/9257395921';
  static const _testBanner = 'ca-app-pub-3940256099942544/6300978111';
  static const _testInterstitial =
      'ca-app-pub-3940256099942544/1033173712';
  static const _testNative = 'ca-app-pub-3940256099942544/2247696110';
  static const _testRewarded =
      'ca-app-pub-3940256099942544/5224354917';
  static const _testRewardedInterstitial =
      'ca-app-pub-3940256099942544/5354046379';

  static String get appId =>
      useTestAds ? (_androidAppId) : (_androidAppId);

  static String get appOpen => useTestAds ? _testAppOpen : _androidAppOpen;
  static String get banner => useTestAds ? _testBanner : _androidBanner;
  static String get interstitial =>
      useTestAds ? _testInterstitial : _androidInterstitial;
  static String get native =>
      useTestAds ? _testNative : _androidNative;
  static String get rewarded =>
      useTestAds ? _testRewarded : _androidRewarded;
  static String get rewardedInterstitial =>
      useTestAds ? _testRewardedInterstitial : _androidRewardedInterstitial;
}
