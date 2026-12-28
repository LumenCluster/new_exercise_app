import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../features/profile/domain/entities/user_profile.dart';

/// Firestore-backed persistence for per-user app data: profile, the daily
/// weight/water logs, and the generic AI-plan cache. Each device is
/// identified by an anonymous Firebase Auth user, so data lives at
/// `users/{uid}` and is scoped to that uid by Firestore security rules.
class FirestoreService {
  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  Future<String>? _uidFuture;

  Future<String> get _uid {
    return _uidFuture ??= _signIn();
  }

  Future<String> _signIn() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser ?? (await auth.signInAnonymously()).user;
    return user!.uid;
  }

  /// Firestore/Firebase error codes that are transient and worth retrying,
  /// as opposed to permanent failures like `permission-denied`.
  static const _retryableCodes = {
    'unavailable',
    'deadline-exceeded',
    'aborted',
    'internal',
    'network-request-failed',
  };

  /// Runs [op], retrying transient failures with exponential backoff
  /// (~0.3s, 0.6s, 1.2s). Non-transient errors are rethrown immediately.
  Future<T> _retry<T>(Future<T> Function() op, {int maxAttempts = 4}) async {
    var attempt = 0;
    while (true) {
      try {
        return await op();
      } on FirebaseException catch (e) {
        attempt++;
        if (!_retryableCodes.contains(e.code) || attempt >= maxAttempts) {
          rethrow;
        }
        await Future<void>.delayed(
          Duration(milliseconds: 300 * (1 << (attempt - 1))),
        );
      }
    }
  }

  Future<DocumentReference<Map<String, dynamic>>> get _userDoc async {
    final uid = await _uid;
    return FirebaseFirestore.instance.collection('users').doc(uid);
  }

  Future<CollectionReference<Map<String, dynamic>>> _subcollection(String name) async {
    final userDoc = await _userDoc;
    return userDoc.collection(name);
  }

  /// Daily weight check-in, keyed by yyyy-MM-dd.
  Future<void> logWeight(String date, double weight) async {
    final col = await _subcollection('weight_logs');
    await _retry(() => col.doc(date).set({'weight': weight}));
  }

  Future<double?> getWeightForDate(String date) async {
    final col = await _subcollection('weight_logs');
    final snap = await _retry(() => col.doc(date).get());
    final weight = snap.data()?['weight'];
    return (weight as num?)?.toDouble();
  }

  /// Full weight history, oldest first.
  Future<List<Map<String, dynamic>>> getWeightHistory() async {
    final col = await _subcollection('weight_logs');
    final snap = await _retry(() => col.orderBy(FieldPath.documentId).get());
    return snap.docs.map((d) => {'date': d.id, 'weight': d.data()['weight']}).toList();
  }

  /// Glasses of water logged for a given day, keyed by yyyy-MM-dd.
  Future<void> setWaterGlasses(String date, int glasses) async {
    final col = await _subcollection('water_logs');
    await _retry(() => col.doc(date).set({'glasses': glasses}));
  }

  Future<int?> getWaterGlasses(String date) async {
    final col = await _subcollection('water_logs');
    final snap = await _retry(() => col.doc(date).get());
    return (snap.data()?['glasses'] as num?)?.toInt();
  }

  Future<void> setWorkoutSetsPlayed(String date, int sets) async {
    final col = await _subcollection('workout_logs');
    await _retry(() => col.doc(date).set({'setsPlayed': sets}));
  }

  Future<int?> getWorkoutSetsPlayed(String date) async {
    final col = await _subcollection('workout_logs');
    final snap = await _retry(() => col.doc(date).get());
    return (snap.data()?['setsPlayed'] as num?)?.toInt();
  }

  /// Records a meal as eaten on [date], keyed by the meal's cache key.
  Future<void> logMeal(String date, String mealKey, int calories) async {
    final col = await _subcollection('meal_logs');
    await _retry(() => col.doc(date).set({
          'meals': {mealKey: calories},
        }, SetOptions(merge: true)));
  }

  /// Cache keys of the meals logged on [date].
  Future<Set<String>> getLoggedMeals(String date) async {
    final col = await _subcollection('meal_logs');
    final snap = await _retry(() => col.doc(date).get());
    final meals = snap.data()?['meals'] as Map<String, dynamic>?;
    return meals?.keys.toSet() ?? {};
  }

  /// Dates (yyyy-MM-dd) on which the user logged at least one meal.
  Future<List<String>> getMealLogDates() async {
    final col = await _subcollection('meal_logs');
    final snap = await _retry(() => col.get());
    return [
      for (final doc in snap.docs)
        if ((doc.data()['meals'] as Map?)?.isNotEmpty ?? false) doc.id,
    ];
  }

  /// Stores one finished (or left early) workout session.
  Future<void> addWorkoutSession(Map<String, dynamic> session) async {
    final col = await _subcollection('workout_sessions');
    await _retry(
      () => col.add({...session, 'createdAt': FieldValue.serverTimestamp()}),
    );
  }

  /// Every recorded workout session, newest first.
  Future<List<Map<String, dynamic>>> getWorkoutSessions() async {
    final col = await _subcollection('workout_sessions');
    final snap =
        await _retry(() => col.orderBy('startedAt', descending: true).get());
    return [for (final doc in snap.docs) doc.data()];
  }

  /// Dates (yyyy-MM-dd) on which the user played at least one workout set.
  Future<List<String>> getActiveWorkoutDates() async {
    final col = await _subcollection('workout_logs');
    final snap =
        await _retry(() => col.where('setsPlayed', isGreaterThan: 0).get());
    return [for (final doc in snap.docs) doc.id];
  }

  /// Generic string cache, used to remember AI-generated content (e.g. a
  /// day's meal/workout plan) so it isn't regenerated more than once per day.
  Future<void> setCacheValue(String key, String value) async {
    final col = await _subcollection('cache');
    await _retry(() => col.doc(key).set({'value': value}));
  }

  Future<String?> getCacheValue(String key) async {
    final col = await _subcollection('cache');
    final snap = await _retry(() => col.doc(key).get());
    return snap.data()?['value'] as String?;
  }

  Future<void> saveProfile(UserProfile profile) async {
    final userDoc = await _userDoc;
    await _retry(
      () => userDoc.set({'profile': profile.toJson()}, SetOptions(merge: true)),
    );
  }

  Future<UserProfile?> getProfile() async {
    final userDoc = await _userDoc;
    final snap = await _retry(() => userDoc.get());
    final data = snap.data()?['profile'];
    if (data == null) return null;
    return UserProfile.fromJson(Map<String, dynamic>.from(data as Map));
  }

  /// Deletes the given docs in chunks (Firestore batches max out at 500 ops).
  Future<void> _deleteDocs(List<DocumentSnapshot<Map<String, dynamic>>> docs) async {
    const chunkSize = 400;
    for (var i = 0; i < docs.length; i += chunkSize) {
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in docs.skip(i).take(chunkSize)) {
        batch.delete(doc.reference);
      }
      await _retry(() => batch.commit());
    }
  }

  Future<void> _deleteAll(CollectionReference<Map<String, dynamic>> col) async {
    final snap = await _retry(() => col.get());
    await _deleteDocs(snap.docs);
  }

  /// Every per-user collection holding logged progress.
  static const _progressCollections = [
    'weight_logs',
    'water_logs',
    'workout_logs',
    'workout_sessions',
    'meal_logs',
  ];

  /// Cache entries that are generated content (AI meal plans), as opposed to
  /// user settings like `settings_*` / `reminders_*` / premium status.
  static bool _isGeneratedCacheKey(String key) =>
      key.startsWith('meal_plan_') || key.startsWith('completed_exercises_');

  /// Used by "Restart Data": wipes all logged progress (weight, water,
  /// workouts, meals) and generated meal plans, but keeps the profile and
  /// the user's settings (premium, reminders, sound, language...).
  Future<void> clearTrackingData() async {
    for (final name in _progressCollections) {
      await _deleteAll(await _subcollection(name));
    }
    final cacheCol = await _subcollection('cache');
    final cache = await _retry(() => cacheCol.get());
    await _deleteDocs(cache.docs.where((d) => _isGeneratedCacheKey(d.id)).toList());
  }

  /// Used by "Delete Data": wipes everything, including the profile, so
  /// the app falls back to onboarding on next launch.
  Future<void> clearAllData() async {
    final userDoc = await _userDoc;
    await _retry(
      () => userDoc.set({'profile': FieldValue.delete()}, SetOptions(merge: true)),
    );
    await _deleteAll(await _subcollection('cache'));
    for (final name in _progressCollections) {
      await _deleteAll(await _subcollection(name));
    }
  }
}
