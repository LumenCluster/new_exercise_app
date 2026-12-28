import 'dart:async';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class AdsBootstrap {
  AdsBootstrap._();

  static Future<void>? _initializing;

  static Future<void> ensureInitialized() {
    return _initializing ??= MobileAds.instance.initialize().then((_) {});
  }
}
