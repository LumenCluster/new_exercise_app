import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

class AdFreeSession {
  AdFreeSession._();

  static final AdFreeSession instance = AdFreeSession._();
  static const _key = 'ad_free_until_ms';
  DateTime? _until;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_key);
    _until = ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  bool get isActive =>
      _until != null && DateTime.now().isBefore(_until!);

  Duration get remaining =>
      isActive ? _until!.difference(DateTime.now()) : Duration.zero;

  Future<void> activate({Duration duration = const Duration(minutes: 30)}) async {
    _until = DateTime.now().add(duration);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, _until!.millisecondsSinceEpoch);
  }
}
