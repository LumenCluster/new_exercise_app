import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/database/firestore_service.dart';
// import '../../../core/localization/app_language.dart'; // used by language selection (disabled)
import '../../../core/localization/app_localizations.dart';
// import '../../../core/localization/locale_provider.dart'; // used by language selection (disabled)
import '../../../core/notifications/notification_service.dart';
// import '../../../core/notifications/reminder_preferences.dart'; // used by sound settings (disabled)
import '../../../core/widgets/app_bottom_nav_bar.dart';
import '../../meal_plan/presentation/providers/meal_plan_provider.dart';
import '../../meal_plan/presentation/providers/weekly_meal_plan_provider.dart';
import '../../tracking/presentation/providers/meal_log_provider.dart';
import '../../tracking/presentation/providers/workout_progress_provider.dart';
import '../../tracking/presentation/providers/water_intake_provider.dart';
import '../../tracking/presentation/providers/weight_log_provider.dart';
import '../domain/entities/user_profile.dart';
import 'pages/profile_input_screen.dart';
import 'providers/profile_provider.dart';
import 'upgrade_premium_screen.dart';
import 'reminders_screen.dart';
import '../../../ads/ad_free_session.dart';
import '../../../ads/ad_ids.dart';
import '../../../ads/rewarded_ad_manager.dart';
import '../../../ads/native_ad_widget.dart';

class ProfileSettingsScreen extends StatefulWidget {
  final UserProfile? profile;

  const ProfileSettingsScreen({super.key, this.profile});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  // Theme Colors
  static const backgroundColor = Color(0xFFF7F3E7);
  static const primaryDark = Color(0xFF15271B);
  static const activeGreen = Color(0xFF95C637);
  static const activeGreenBg = Color(0xFFEBF5DB);
  static const cardWhite = Colors.white;
  static const textPrimary = Color(0xFF1E293B);
  static const textSecondary = Color(0xFF64748B);
  static const subtitleColor = Color(0xFF838383);
  static const borderColor = Color(0xFFE2E8F0);
  static const dividerColor = Color(0xFFE2E8F0);

  bool _settingsLoaded = false;
  bool _remindersEnabled = true;
  // Sound & vibration settings temporarily disabled.
  // bool _soundEnabled = true;
  // bool _voiceCuesEnabled = true;
  // double _volume = 0.7;
  // bool _wearableConnected = true;
  bool _isPremium = false;
  bool _busy = false;

  /// Live profile from [ProfileProvider], so edits made here (or anywhere
  /// else) show immediately on every screen.
  UserProfile? _profile;

  @override
  void initState() {
    super.initState();
    _profile = widget.profile;
    _loadSettings();
    RewardedAdManager.instance.preload();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _profile = context.watch<ProfileProvider>().profile ?? widget.profile;
  }

  Future<void> _loadSettings() async {
    final db = FirestoreService();
    final reminders = await db.getCacheValue('settings_reminders_enabled');
    // final sound = await db.getCacheValue('settings_sound_enabled');
    // final voice = await db.getCacheValue('settings_voice_enabled');
    // final volume = await db.getCacheValue('settings_volume');
    // final wearable = await db.getCacheValue('settings_wearable_connected');
    final premium = await db.getCacheValue('settings_premium');
    if (!mounted) return;
    setState(() {
      _remindersEnabled = reminders != null ? reminders == 'true' : true;
      // _soundEnabled = sound != null ? sound == 'true' : true;
      // _voiceCuesEnabled = voice != null ? voice == 'true' : true;
      // _volume = volume != null ? double.tryParse(volume) ?? 0.7 : 0.7;
      // _wearableConnected = wearable != null ? wearable == 'true' : true;
      _isPremium = premium == 'true';
      _settingsLoaded = true;
    });
  }

  Future<void> _persist(String key, String value) async {
    await FirestoreService().setCacheValue(key, value);
  }

  Future<void> _watchForAdFreeSession() async {
    if (!RewardedAdManager.instance.isReady) {
      await RewardedAdManager.instance.preload();
      if (!mounted) return;
      if (!RewardedAdManager.instance.isReady) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('The ad is not ready yet. Please try again shortly.')),
        );
        return;
      }
    }
    final earned = await RewardedAdManager.instance.show();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          earned
              ? 'Ad-free session unlocked for 30 minutes.'
              : 'No reward was earned.',
        ),
      ),
    );
  }

  /// Formats a weight/height without a trailing ".0".
  String _numText(double? v) {
    if (v == null) return '';
    return v == v.roundToDouble() ? v.toInt().toString() : v.toString();
  }

  /// Opens the edit-profile sheet, or onboarding if there's no profile yet.
  Future<void> _editProfile() async {
    final profile = _profile;
    if (profile == null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileInputScreen()));
      return;
    }

    final nameCtrl = TextEditingController(text: profile.name ?? '');
    final ageCtrl = TextEditingController(text: profile.age > 0 ? '${profile.age}' : '');
    final heightCtrl = TextEditingController(text: _numText(profile.heightCm > 0 ? profile.heightCm : null));
    final weightCtrl = TextEditingController(text: _numText(profile.currentWeightKg > 0 ? profile.currentWeightKg : null));
    final targetCtrl = TextEditingController(text: _numText(profile.targetWeightKg));
    Goal goal = profile.goal;
    String? error;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: backgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
          child: StatefulBuilder(
            builder: (sheetContext, setSheet) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(context.tr('settings_edit_profile_title'),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textPrimary)),
                  const SizedBox(height: 16),
                  _editField(nameCtrl, context.tr('settings_edit_name'), TextInputType.text),
                  const SizedBox(height: 12),
                  _editField(ageCtrl, context.tr('label_age'), TextInputType.number),
                  const SizedBox(height: 12),
                  _editField(heightCtrl, context.tr('label_height'),
                      const TextInputType.numberWithOptions(decimal: true), suffix: 'cm'),
                  const SizedBox(height: 12),
                  _editField(weightCtrl, context.tr('label_weight'),
                      const TextInputType.numberWithOptions(decimal: true), suffix: 'kg'),
                  const SizedBox(height: 12),
                  _editField(targetCtrl, context.tr('label_target_weight'),
                      const TextInputType.numberWithOptions(decimal: true), suffix: 'kg'),
                  const SizedBox(height: 16),
                  Text(context.tr('label_primary_goal'),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textSecondary)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final g in Goal.values) ...[
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setSheet(() => goal = g),
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: BoxDecoration(
                                color: goal == g ? activeGreenBg : cardWhite,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: goal == g ? activeGreen : borderColor, width: 1.5),
                              ),
                              child: Text(
                                context.tr('settings_goal_${g.name}'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: goal == g ? primaryDark : textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(error!, style: const TextStyle(fontSize: 11, color: Color(0xFFEF5350))),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          child: Text(context.tr('common_cancel')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: primaryDark),
                          onPressed: () {
                            final age = int.tryParse(ageCtrl.text.trim());
                            final height = double.tryParse(heightCtrl.text.trim());
                            final weight = double.tryParse(weightCtrl.text.trim());
                            final hasTarget = targetCtrl.text.trim().isNotEmpty;
                            final target = hasTarget ? double.tryParse(targetCtrl.text.trim()) : null;
                            if (age == null || age <= 0 || height == null || height <= 0 ||
                                weight == null || weight <= 0 || (hasTarget && (target == null || target <= 0))) {
                              setSheet(() => error = context.tr('settings_edit_invalid'));
                              return;
                            }
                            Navigator.of(sheetContext).pop();
                            _saveProfileEdits(
                              name: nameCtrl.text.trim(),
                              age: age,
                              heightCm: height,
                              currentWeightKg: weight,
                              targetWeightKg: target,
                              goal: goal,
                            );
                          },
                          child: Text(context.tr('common_save')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _editField(TextEditingController controller, String label, TextInputType type, {String? suffix}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textSecondary)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: type,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: cardWhite,
            suffixText: suffix,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: borderColor)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: borderColor)),
          ),
        ),
      ],
    );
  }

  Future<void> _saveProfileEdits({
    required String name,
    required int age,
    required double heightCm,
    required double currentWeightKg,
    required double? targetWeightKg,
    required Goal goal,
  }) async {
    final profile = _profile;
    if (profile == null) return;
    final updated = UserProfile.fromJson({
      ...profile.toJson(),
      'name': name.isEmpty ? null : name,
      'age': age,
      'heightCm': heightCm,
      'currentWeightKg': currentWeightKg,
      'targetWeightKg': targetWeightKg,
      'goal': goal.name,
      'primaryGoal': ProfileProvider.primaryGoalFor(goal, profile.primaryGoal),
    });
    final goalChanged = profile.goal != updated.goal ||
        profile.targetWeightKg != updated.targetWeightKg ||
        profile.currentWeightKg != updated.currentWeightKg ||
        profile.heightCm != updated.heightCm ||
        profile.age != updated.age;
    final mealPlanProvider = context.read<MealPlanProvider>();
    try {
      // Updates every screen immediately, then persists.
      await context.read<ProfileProvider>().save(updated);
      // Calorie/macro targets depend on goal & body stats — recompute them.
      if (goalChanged) mealPlanProvider.submitProfileAndGenerate(updated);
      if (!mounted) return;
      _toast(context.tr('settings_profile_saved_toast'));
    } catch (e) {
      debugPrint('Save profile failed: $e');
      if (!mounted) return;
      _toast(context.tr('settings_profile_save_error'));
    }
  }

  // ---------------------------------------------------------------------
  // Rest days
  // ---------------------------------------------------------------------

  /// Short weekday keys indexed by weekday-1 (0 = Monday … 6 = Sunday).
  static const _shortWeekdayKeys = [
    'weekday_mon', 'weekday_tue', 'weekday_wed', 'weekday_thu', 'weekday_fri', 'weekday_sat', 'weekday_sun',
  ];

  /// Comma-separated short names of the current rest days, Mon→Sun, for the
  /// settings row trailing text.
  String _restDaysSummary() {
    final days = {...?_profile?.restDays};
    if (days.isEmpty) return context.tr('settings_rest_days_none');
    final ordered = [for (var w = 1; w <= 7; w++) if (days.contains(w)) context.tr(_shortWeekdayKeys[w - 1])];
    return ordered.join(', ');
  }

  Future<void> _showRestDaysDialog() async {
    final selected = {...?_profile?.restDays};
    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: backgroundColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(context.tr('settings_rest_days_dialog_title'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textPrimary)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('settings_rest_days_hint'),
                  style: const TextStyle(fontSize: 12, color: textSecondary)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var w = 1; w <= 7; w++)
                    GestureDetector(
                      onTap: () => setDialogState(() => selected.contains(w) ? selected.remove(w) : selected.add(w)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: selected.contains(w) ? activeGreenBg : cardWhite,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected.contains(w) ? activeGreen : borderColor,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          context.tr(_shortWeekdayKeys[w - 1]),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: selected.contains(w) ? primaryDark : textSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(context.tr('common_cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: primaryDark),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                final ordered = [for (var w = 1; w <= 7; w++) if (selected.contains(w)) w];
                _saveRestDays(ordered);
              },
              child: Text(context.tr('common_save')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveRestDays(List<int> restDays) async {
    final profile = _profile;
    if (profile == null) return;
    final updated = UserProfile.fromJson({
      ...profile.toJson(),
      'restDays': restDays,
    });
    try {
      await context.read<ProfileProvider>().save(updated);
      if (!mounted) return;
      _toast(context.tr('settings_rest_days_saved_toast'));
    } catch (e) {
      debugPrint('Save rest days failed: $e');
      if (!mounted) return;
      _toast(context.tr('settings_profile_save_error'));
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    // final currentLanguage = languageForCode(context.watch<LocaleProvider>().locale.languageCode);

    return Scaffold(
      backgroundColor: backgroundColor,
      body: SafeArea(
        child: Stack(
          children: [
            if (!_settingsLoaded)
              const Center(child: CircularProgressIndicator())
            else
              SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 90),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 24),
                    _buildUserProfileCard(),
                    const SizedBox(height: 24),

                    // Preferences Section
                    _buildSectionTitle(context.tr('settings_section_preferences')),
                    const SizedBox(height: 7),
                    _buildSettingsGroup([
                      _SettingsItem(
                        icon: Icons.notifications_outlined,
                        iconBg: const Color(0xFFEBF5DB),
                        iconColor: activeGreen,
                        title: context.tr('settings_reminders_title'),
                        subtitle: context.tr('settings_reminders_subtitle'),
                        trailingText: _remindersEnabled ? context.tr('settings_on') : context.tr('settings_off'),
                        trailingTextColor: _remindersEnabled ? activeGreen : textSecondary,
                        onTap: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(builder: (context) => RemindersScreen(profile: _profile)),
                          );
                          // Reflect the master switch the user may have changed.
                          final enabled = await FirestoreService().getCacheValue('settings_reminders_enabled');
                          if (!mounted) return;
                          setState(() => _remindersEnabled = enabled != null ? enabled == 'true' : true);
                        },
                      ),
                      _SettingsItem(
                        icon: Icons.self_improvement_rounded,
                        iconBg: const Color(0xFFE0F2F1),
                        iconColor: const Color(0xFF26A69A),
                        title: context.tr('settings_rest_days_title'),
                        subtitle: context.tr('settings_rest_days_subtitle'),
                        trailingText: _restDaysSummary(),
                        trailingTextColor: const Color(0xFF26A69A),
                        onTap: _showRestDaysDialog,
                      ),
                      // TODO: Sound & vibration temporarily disabled.
                      // _SettingsItem(
                      //   icon: Icons.volume_up_outlined,
                      //   iconBg: const Color(0xFFF3E5F5),
                      //   iconColor: const Color(0xFFAB47BC),
                      //   title: context.tr('settings_sound_title'),
                      //   subtitle: context.tr('settings_sound_subtitle'),
                      //   onTap: _showSoundSettingsDialog,
                      // ),
                      // TODO: Language selection temporarily disabled.
                      // _SettingsItem(
                      //   icon: Icons.language_outlined,
                      //   iconBg: const Color(0xFFE1F5FE),
                      //   iconColor: const Color(0xFF29B6F6),
                      //   title: context.tr('settings_language_title'),
                      //   subtitle: context.tr('settings_language_subtitle'),
                      //   trailingText: currentLanguage.nativeName,
                      //   trailingTextColor: const Color(0xFF29B6F6),
                      //   onTap: _showLanguageDialog,
                      // ),
                      // TODO: Wearable sync temporarily disabled.
                      // _SettingsItem(
                        // icon: Icons.sync_rounded,
                        // iconBg: const Color(0xFFE0F2F1),
                        // iconColor: const Color(0xFF26A69A),
                        // title: context.tr('settings_wearable_title'),
                        // subtitle: context.tr('settings_wearable_subtitle'),
                        // trailingText: _wearableConnected ? context.tr('settings_connected') : context.tr('settings_not_connected'),
                        // trailingTextColor: _wearableConnected ? const Color(0xFF26A69A) : textSecondary,
                        // onTap: _showWearableDialog,
                      // ),
                    ]),
                    const SizedBox(height: 20),

                    // Account & Data Section
                    _buildSectionTitle(context.tr('settings_section_account_data')),
                    const SizedBox(height: 7),
                    _buildSettingsGroup([
                      _SettingsItem(
                        icon: Icons.restart_alt_rounded,
                        iconBg: const Color(0xFFFFF3E0),
                        iconColor: const Color(0xFFE08A00),
                        title: context.tr('settings_restart_data_title'),
                        subtitle: context.tr('settings_restart_data_subtitle'),
                        onTap: _confirmRestartData,
                      ),
                      _SettingsItem(
                        icon: Icons.delete_outline_rounded,
                        iconBg: const Color(0xFFFFEBEE),
                        iconColor: const Color(0xFFEF5350),
                        title: context.tr('settings_delete_data_title'),
                        subtitle: context.tr('settings_delete_data_subtitle'),
                        onTap: _confirmDeleteData,
                      ),
                    ]),
                    const SizedBox(height: 20),

                    // Upgrade Section
                    _buildSectionTitle(context.tr('settings_section_upgrade')),
                    const SizedBox(height: 7),
                    _buildSettingsGroup([
                      _SettingsItem(
                        icon: Icons.workspace_premium_outlined,
                        iconBg: const Color(0xFFFFF8E1),
                        iconColor: const Color(0xFFFFB300),
                        title: _isPremium ? context.tr('settings_premium_active_title') : context.tr('settings_premium_title'),
                        subtitle: _isPremium
                            ? context.tr('settings_premium_active_subtitle')
                            : context.tr('settings_premium_subtitle'),
                        onTap: _isPremium
                            ? null
                            : () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (context) => const UpgradePremiumScreen()),
                                ),
                        customWidget: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                          decoration: BoxDecoration(
                            color: _isPremium ? activeGreenBg : const Color(0xFFFDEBC2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _isPremium ? context.tr('settings_active_badge') : context.tr('settings_upgrade_badge'),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: _isPremium ? activeGreen : const Color(0xFFB26004),
                            ),
                          ),
                        ),
                      ),
                      if (AdIds.rewarded.isNotEmpty)
                        _SettingsItem(
                          icon: Icons.play_circle_outline_rounded,
                          iconBg: const Color(0xFFE0F2F1),
                          iconColor: const Color(0xFF26A69A),
                          title: 'Watch ad for 30 minutes ad-free',
                          subtitle: AdFreeSession.instance.isActive
                              ? 'Active for ${AdFreeSession.instance.remaining.inMinutes} more min'
                              : 'Optional reward - no purchase needed',
                          onTap: RewardedAdManager.instance.isReady
                              ? _watchForAdFreeSession
                              : () async {
                                  await RewardedAdManager.instance.preload();
                                  if (mounted) setState(() {});
                                },
                          customWidget: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: RewardedAdManager.instance.isReady
                                  ? activeGreenBg
                                  : borderColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              RewardedAdManager.instance.isReady
                                  ? 'WATCH'
                                  : 'LOADING',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: RewardedAdManager.instance.isReady
                                    ? activeGreen
                                    : textSecondary,
                              ),
                            ),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 20),

                    // P1: Native ad between Upgrade and Support.
                    const NooraniNativeAd(),
                    const SizedBox(height: 20),

                    // Support Section
                    _buildSectionTitle(context.tr('settings_section_support')),
                    const SizedBox(height: 7),
                    _buildSettingsGroup([
                      _SettingsItem(
                        icon: Icons.star_border_rounded,
                        iconBg: const Color(0xFFEBF5DB),
                        iconColor: activeGreen,
                        title: context.tr('settings_rate_us_title'),
                        subtitle: context.tr('settings_rate_us_subtitle'),
                        onTap: _showRatingDialog,
                      ),
                      _SettingsItem(
                        icon: Icons.share_outlined,
                        iconBg: const Color(0xFFF3E5F5),
                        iconColor: const Color(0xFFAB47BC),
                        title: context.tr('settings_share_app_title'),
                        subtitle: context.tr('settings_share_app_subtitle'),
                        onTap: _showShareSheet,
                      ),
                      _SettingsItem(
                        icon: Icons.chat_bubble_outline_rounded,
                        iconBg: const Color(0xFFE1F5FE),
                        iconColor: const Color(0xFF29B6F6),
                        title: context.tr('settings_feedback_title'),
                        subtitle: context.tr('settings_feedback_subtitle'),
                        onTap: _showFeedbackDialog,
                      ),
                      _SettingsItem(
                        icon: Icons.shield_outlined,
                        iconBg: const Color(0xFFEFEFE9),
                        iconColor: textSecondary,
                        title: context.tr('settings_privacy_policy_title'),
                        subtitle: context.tr('settings_privacy_policy_subtitle'),
                        onTap: _showPrivacyPolicySheet,
                      ),
                    ]),
                  ],
                ),
              ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: AppBottomNavBar(currentTab: AppTab.profile, profile: _profile),
            ),
            if (_busy)
              Container(
                color: Colors.black26,
                child: const Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // Preferences
  // ---------------------------------------------------------------------

  // Sound & vibration settings temporarily disabled.
  // Future<void> _showSoundSettingsDialog() async {
  //   bool sound = _soundEnabled;
  //   bool voice = _voiceCuesEnabled;
  //   double volume = _volume;
  //   await showDialog(
  //     context: context,
  //     builder: (context) => StatefulBuilder(
  //       builder: (context, setDialogState) => AlertDialog(
  //         title: Text(context.tr('settings_sound_title')),
  //         content: Column(
  //           mainAxisSize: MainAxisSize.min,
  //           children: [
  //             SwitchListTile(
  //               contentPadding: EdgeInsets.zero,
  //               title: Text(context.tr('settings_sound_effects')),
  //               value: sound,
  //               activeThumbColor: activeGreen,
  //               onChanged: (v) => setDialogState(() => sound = v),
  //             ),
  //             SwitchListTile(
  //               contentPadding: EdgeInsets.zero,
  //               title: Text(context.tr('settings_voice_cues')),
  //               value: voice,
  //               activeThumbColor: activeGreen,
  //               onChanged: (v) => setDialogState(() => voice = v),
  //             ),
  //             Row(
  //               children: [
  //                 const Icon(Icons.volume_down, size: 18, color: textSecondary),
  //                 Expanded(
  //                   child: Slider(
  //                     value: volume,
  //                     activeColor: activeGreen,
  //                     onChanged: (v) => setDialogState(() => volume = v),
  //                   ),
  //                 ),
  //                 const Icon(Icons.volume_up, size: 18, color: textSecondary),
  //               ],
  //             ),
  //           ],
  //         ),
  //         actions: [
  //           TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('common_cancel'))),
  //           FilledButton(
  //             onPressed: () async {
  //               setState(() {
  //                 _soundEnabled = sound;
  //                 _voiceCuesEnabled = voice;
  //                 _volume = volume;
  //               });
  //               await _persist('settings_sound_enabled', sound.toString());
  //               await _persist('settings_voice_enabled', voice.toString());
  //               await _persist('settings_volume', volume.toString());
  //               // Scheduled reminders pick up the new sound preference.
  //               if (mounted) await ReminderScheduler.refresh(this.context);
  //               if (context.mounted) Navigator.pop(context);
  //             },
  //             child: Text(context.tr('common_save')),
  //           ),
  //         ],
  //       ),
  //     ),
  //   );
  // }

  // Language selection temporarily disabled.
  // Future<void> _showLanguageDialog() async {
  //   final localeProvider = context.read<LocaleProvider>();
  //   final currentCode = localeProvider.locale.languageCode;
  //   final selected = await showDialog<AppLanguage>(
  //     context: context,
  //     builder: (context) => SimpleDialog(
  //       title: Text(context.tr('settings_choose_language')),
  //       children: [
  //         RadioGroup<String>(
  //           groupValue: currentCode,
  //           onChanged: (code) => Navigator.pop(
  //             context,
  //             kSupportedLanguages.firstWhere((lang) => lang.code == code),
  //           ),
  //           child: Column(
  //             mainAxisSize: MainAxisSize.min,
  //             children: kSupportedLanguages
  //                 .map((lang) => RadioListTile<String>(
  //                       title: Text(lang.nativeName),
  //                       subtitle: lang.nativeName != lang.englishName ? Text(lang.englishName) : null,
  //                       value: lang.code,
  //                       activeColor: activeGreen,
  //                     ))
  //                 .toList(),
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  //   if (selected != null && selected.code != currentCode) {
  //     await localeProvider.setLanguageCode(selected.code);
  //     if (!mounted) return;
  //     _toast(context.tr('settings_language_set_to', {'language': selected.nativeName}));
  //   }
  // }

  // Wearable sync temporarily disabled.
  // Future<void> _showWearableDialog() async {
    // final connected = _wearableConnected;
    // await showDialog(
      // context: context,
      // builder: (context) => AlertDialog(
        // title: Text(context.tr('settings_wearable_title')),
        // content: Text(
          // connected
              // ? context.tr('settings_wearable_connected_body')
              // : context.tr('settings_wearable_disconnected_body'),
        // ),
        // actions: [
          // TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('common_close'))),
          // FilledButton(
            // onPressed: () async {
              // final message = !connected
                  // ? context.tr('settings_wearable_connected_toast')
                  // : context.tr('settings_wearable_disconnected_toast');
              // setState(() => _wearableConnected = !connected);
              // await _persist('settings_wearable_connected', (!connected).toString());
              // if (context.mounted) Navigator.pop(context);
              // _toast(message);
            // },
            // child: Text(connected ? context.tr('settings_disconnect') : context.tr('settings_connect')),
          // ),
        // ],
      // ),
    // );
  // }

  // ---------------------------------------------------------------------
  // Account & Data
  // ---------------------------------------------------------------------

  Future<void> _confirmRestartData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('settings_restart_data_title')),
        content: Text(context.tr('settings_restart_data_confirm_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.tr('common_cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE08A00)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('settings_reset')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final waterProvider = context.read<WaterIntakeProvider>();
    final weightProvider = context.read<WeightLogProvider>();
    final mealPlanProvider = context.read<MealPlanProvider>();
    final weeklyPlanProvider = context.read<WeeklyMealPlanProvider>();
    final workoutProvider = context.read<WorkoutProgressProvider>();
    final mealLogProvider = context.read<MealLogProvider>();
    setState(() => _busy = true);
    try {
      await FirestoreService().clearTrackingData();
      if (!mounted) return;
      await waterProvider.load();
      await weightProvider.load();
      await workoutProvider.load();
      await mealLogProvider.load();
      weeklyPlanProvider.clear();
      final profile = _profile;
      if (profile != null) {
        await mealPlanProvider.submitProfileAndGenerate(profile);
      }
      if (!mounted) return;
      _toast(context.tr('settings_restart_data_success_toast'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('settings_delete_data_title')),
        content: Text(context.tr('settings_delete_data_confirm_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.tr('common_cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF5350)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('settings_delete_everything')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final waterProvider = context.read<WaterIntakeProvider>();
    final weightProvider = context.read<WeightLogProvider>();
    final weeklyPlanProvider = context.read<WeeklyMealPlanProvider>();
    final workoutProvider = context.read<WorkoutProgressProvider>();
    final mealLogProvider = context.read<MealLogProvider>();
    final profileProvider = context.read<ProfileProvider>();
    setState(() => _busy = true);
    try {
      await FirestoreService().clearAllData();
      await NotificationService().cancelAll();
      if (!mounted) return;
      profileProvider.clear();
      await waterProvider.load();
      await weightProvider.load();
      await workoutProvider.load();
      await mealLogProvider.load();
      weeklyPlanProvider.clear();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const ProfileInputScreen()),
        (route) => false,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------------
  // Support
  // ---------------------------------------------------------------------

  Future<void> _showRatingDialog() async {
    int rating = 0;
    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(context.tr('settings_rate_us_title')),
          // 5 stars must fit narrow dialogs: compact buttons, and scale the
          // whole row down if it still doesn't fit.
          content: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(5, (i) {
                final filled = i < rating;
                return IconButton(
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  icon: Icon(
                    filled ? Icons.star_rounded : Icons.star_border_rounded,
                    color: const Color(0xFFFFB300),
                    size: 28,
                  ),
                  onPressed: () => setDialogState(() => rating = i + 1),
                );
              }),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('common_cancel'))),
            FilledButton(
              onPressed: rating == 0
                  ? null
                  : () async {
                      final message = context.tr('settings_rate_us_submit_toast', {'rating': '$rating'});
                      await _persist('settings_rating', rating.toString());
                      if (context.mounted) Navigator.pop(context);
                      _toast(message);
                    },
              child: Text(context.tr('common_submit')),
            ),
          ],
        ),
      ),
    );
  }

  /// Public store link included in every share.
  static const _appStoreLink =
      'https://play.google.com/store/apps/details?id=com.lumencluster.noorishhub';

  /// Opens the system share sheet (WhatsApp, Instagram, Telegram, Gmail,
  /// SMS, Copy, ...) with the share message + store link.
  Future<void> _showShareSheet() async {
    final shareText = '${context.tr('settings_share_text')}\n$_appStoreLink';
    final subject = context.tr('app_title');
    // iPad needs an anchor rect for the share popover.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
    try {
      await SharePlus.instance.share(
        ShareParams(text: shareText, subject: subject, sharePositionOrigin: origin),
      );
    } catch (e) {
      // No share target available: fall back to copying the link.
      debugPrint('Share failed: $e');
      await Clipboard.setData(ClipboardData(text: shareText));
      if (!mounted) return;
      _toast(context.tr('settings_copied_toast'));
    }
  }

  Future<void> _showFeedbackDialog() async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('settings_feedback_title')),
        content: TextField(
          controller: controller,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: context.tr('settings_feedback_hint'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.tr('common_cancel'))),
          FilledButton(
            onPressed: () async {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              final key = 'feedback_${DateTime.now().toIso8601String()}';
              final message = context.tr('settings_feedback_thanks_toast');
              await _persist(key, text);
              if (context.mounted) Navigator.pop(context);
              _toast(message);
            },
            child: Text(context.tr('common_submit')),
          ),
        ],
      ),
    );
  }

  Future<void> _showPrivacyPolicySheet() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('settings_privacy_policy_title'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textPrimary)),
              const SizedBox(height: 12),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Text(
                    context.tr('settings_privacy_policy_body'),
                    style: const TextStyle(fontSize: 12, height: 1.6, color: textSecondary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------
  // Static building blocks
  // ---------------------------------------------------------------------

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('settings_header_title'),
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          context.tr('settings_header_subtitle'),
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSecondary),
        ),
      ],
    );
  }

  Widget _buildUserProfileCard() {
    final profile = _profile;
    return InkWell(
      onTap: _editProfile,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(color: activeGreenBg, shape: BoxShape.circle),
              child: const Icon(Icons.person, size: 30, color: primaryDark),
            ),
            const SizedBox(width: 18),
            Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile?.name ?? context.tr('settings_guest_name'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  profile != null
                      ? context.tr('settings_goal_label', {'goal': profile.goal.name.toUpperCase()})
                      : context.tr('settings_complete_profile'),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Color(0xFF6F6F6F)),
                ),
                if (_isPremium) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEBF1DD),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.workspace_premium, size: 12, color: Color(0xFF648B2E)),
                        const SizedBox(width: 4),
                        Text(
                          context.tr('settings_premium_badge'),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF648B2E),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
            const Icon(Icons.edit_outlined, size: 18, color: textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: Colors.black,
      ),
    );
  }

  Widget _buildSettingsGroup(List<_SettingsItem> items) {
    return Container(
      decoration: BoxDecoration(
        color: cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: List.generate(items.length, (index) {
          final item = items[index];
          final isLast = index == items.length - 1;

          return Column(
            children: [
              InkWell(
                onTap: item.onTap,
                borderRadius: BorderRadius.vertical(
                  top: index == 0 ? const Radius.circular(16) : Radius.zero,
                  bottom: isLast ? const Radius.circular(16) : Radius.zero,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: item.iconBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(item.icon, size: 16, color: item.iconColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.subtitle,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: subtitleColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (item.customWidget != null) ...[
                        item.customWidget!,
                        const SizedBox(width: 6),
                      ] else if (item.trailingText != null) ...[
                        Text(
                          item.trailingText!,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: item.trailingTextColor ?? textSecondary,
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              if (!isLast)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Divider(height: 1, thickness: 1, color: dividerColor),
                ),
            ],
          );
        }),
      ),
    );
  }
}

// Data Model Helper
class _SettingsItem {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String? trailingText;
  final Color? trailingTextColor;
  final Widget? customWidget;
  final VoidCallback? onTap;

  _SettingsItem({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    this.trailingText,
    this.trailingTextColor,
    this.customWidget,
    this.onTap,
  });
}
