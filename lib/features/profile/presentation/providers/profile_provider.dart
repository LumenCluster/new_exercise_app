import 'package:flutter/foundation.dart';
import '../../../../core/database/firestore_service.dart';
import '../../domain/entities/user_profile.dart';

/// Single app-wide source of truth for the user's profile.
///
/// Every screen reads the profile from here (via `context.watch`), so an edit
/// made anywhere — e.g. changing the weight goal in Profile Settings or on the
/// Report screen — is reflected immediately on every screen in the stack.
class ProfileProvider extends ChangeNotifier {
  UserProfile? _profile;
  bool _loaded = false;

  UserProfile? get profile => _profile;
  bool get isLoaded => _loaded;

  /// Loads the saved profile from Firestore.
  Future<UserProfile?> load() async {
    _profile = await FirestoreService().getProfile();
    _loaded = true;
    notifyListeners();
    return _profile;
  }

  /// Replaces the in-memory profile without persisting (e.g. right after
  /// onboarding already saved it).
  void set(UserProfile? profile) {
    _profile = profile;
    _loaded = true;
    notifyListeners();
  }

  /// Updates the profile everywhere immediately, then persists it.
  Future<void> save(UserProfile profile) async {
    set(profile);
    await FirestoreService().saveProfile(profile);
  }

  void clear() => set(null);

  /// Onboarding primary-goal id (which picks the workout videos) matching
  /// [goal], so changing the weight goal also changes the exercises.
  /// Keeps "muscle_gain" when the goal is still gain.
  static String primaryGoalFor(Goal goal, String? current) =>
      UserProfile.primaryGoalFor(goal, current);
}
