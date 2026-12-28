import 'dart:async';

class AdGate {
  AdGate._();

  static final AdGate instance = AdGate._();

  bool _fullScreenBusy = false;
  DateTime? _lastFullScreenShown;
  DateTime? _lastInterstitialShown;

  bool get isBusy => _fullScreenBusy;

  bool canShowFullScreen({required bool interstitial}) {
    if (_fullScreenBusy) return false;
    final now = DateTime.now();
    if (_lastFullScreenShown != null &&
        now.difference(_lastFullScreenShown!) < const Duration(seconds: 45)) {
      return false;
    }
    if (interstitial &&
        _lastInterstitialShown != null &&
        now.difference(_lastInterstitialShown!) < const Duration(minutes: 2)) {
      return false;
    }
    return true;
  }

  Future<void> runBusy(Future<void> Function() action,
      {required bool interstitial}) async {
    _fullScreenBusy = true;
    try {
      await action();
    } finally {
      _fullScreenBusy = false;
      _lastFullScreenShown = DateTime.now();
      if (interstitial) _lastInterstitialShown = DateTime.now();
    }
  }
}
