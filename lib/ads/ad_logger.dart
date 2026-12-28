import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';

class AdLog {
  static void _event(
    String name,
    Map<String, Object> parameters,
  ) {
    unawaited(
      FirebaseAnalytics.instance.logEvent(
        name: name,
        parameters: parameters,
      ),
    );
  }

  static void requested(String format, String unitId) {
    if (kDebugMode) debugPrint('[Ads][$format] REQUESTED unit=$unitId');
    _event('ad_requested', {'ad_format': format, 'ad_unit': unitId});
  }

  static void loaded(String format) {
    if (kDebugMode) debugPrint('[Ads][$format] LOADED');
    _event('ad_loaded', {'ad_format': format});
  }

  static void failed(String format, Object error) {
    if (kDebugMode) debugPrint('[Ads][$format] FAILED_TO_LOAD error=$error');
    _event('ad_failed_load', {'ad_format': format, 'error': '$error'});
  }

  static void showed(String format) {
    if (kDebugMode) debugPrint('[Ads][$format] SHOWED');
    _event('ad_showed', {'ad_format': format});
  }

  static void dismissed(String format) {
    if (kDebugMode) debugPrint('[Ads][$format] DISMISSED');
    _event('ad_dismissed', {'ad_format': format});
  }

  static void failedToShow(String format, Object error) {
    if (kDebugMode) debugPrint('[Ads][$format] FAILED_TO_SHOW error=$error');
    _event('ad_failed_show', {'ad_format': format, 'error': '$error'});
  }

  static void skipped(String format, String reason) {
    if (kDebugMode) debugPrint('[Ads][$format] SKIPPED reason=$reason');
    _event('ad_skipped', {'ad_format': format, 'reason': reason});
  }

  static void reward(String format, double amount, String type) {
    if (kDebugMode) {
      debugPrint('[Ads][$format] REWARD_EARNED amount=$amount type=$type');
    }
    _event(
      'ad_reward_earned',
      {'ad_format': format, 'amount': amount, 'reward_type': type},
    );
  }
}
