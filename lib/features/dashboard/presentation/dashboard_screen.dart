import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/notifications/background_activity.dart';
import '../../../core/notifications/reminder_preferences.dart';
import '../../profile/domain/entities/user_profile.dart';
import '../../profile/presentation/providers/profile_provider.dart';
import '../../meal_plan/domain/entities/meal.dart';
import '../../meal_plan/presentation/providers/meal_plan_provider.dart';
import '../../meal_plan/presentation/pages/meal_detail_screen.dart';
import '../../tracking/presentation/providers/meal_log_provider.dart';
import '../../tracking/presentation/providers/water_intake_provider.dart';
import '../../tracking/presentation/providers/workout_progress_provider.dart';
import '../../tracking/presentation/providers/weight_log_provider.dart';
import '../../../core/widgets/app_bottom_nav_bar.dart';
import '../../exercises/presentation/pages/workout_plan_screen.dart';
import '../../../core/localization/app_localizations.dart';
import 'widgets/storage_videos_section.dart';

// --- Shared Theme Colors ---
class DashboardColors {
  static const background = Color(0xFFF7F3E7);
  static const primaryDark = Color(0xFF15271B);
  static const programDark = Color(0xFF15271B);
  static const activeGreen = Color(0xFF95C637);
  static const activeBgGreen = Color(0xFFEBF5DB);
  static const cardWhite = Colors.white;
  static const textPrimary = Color(0xFF15271B);
  static const textSecondary = Color(0xFF64748B);
  static const waterBlue = Color(0xFF29B6F6);
  static const waterLight = Color(0xFFE1F5FE);
  static const emptyGrey = Color(0xFFECECEF);
  static const barIdle = Color(0xFFE3EAF2);
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  UserProfile? _profile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    WidgetsBinding.instance.addPostFrameCallback((_) => _setUpReminders());
  }

  /// Schedules the user's reminders (once per launch), then — on phones whose
  /// battery saver blocks them — asks once to allow background activity.
  Future<void> _setUpReminders() async {
    if (!mounted) return;
    await ReminderScheduler.scheduleOnStartup(context);
    if (!mounted) return;
    await BackgroundActivity.maybePrompt(context);
  }

  /// Keeps [_profile] in sync with [ProfileProvider], so edits made in
  /// Profile Settings (e.g. the weight goal) show here immediately.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.watch<ProfileProvider>();
    if (provider.isLoaded) _profile = provider.profile;
  }

  Future<void> _loadProfile() async {
    final provider = context.read<ProfileProvider>();
    if (!provider.isLoaded) await provider.load();
    if (!mounted) return;
    setState(() {
      _profile = provider.profile;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mealPlanProvider = context.watch<MealPlanProvider>();

    return Scaffold(
      backgroundColor: DashboardColors.background,
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.only(
                left: 20.0,
                right: 20.0,
                top: 12.0,
                bottom: 100.0, // Spacing for floating navbar
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- Header ---
                  _buildHeader(),
                  const SizedBox(height: 16),

                  // --- Current Streak Banner ---
                  _buildStreakCard(),
                  const SizedBox(height: 16),

                  // --- Active Program Banner ---
                  _buildActiveProgramCard(),
                  const SizedBox(height: 20),

                  // --- Today's Workout Section (goal videos from Firebase Storage) ---
                  // Waits for the profile so it lists the user's goal folder
                  // directly instead of loading a fallback folder first.
                  if (!_isLoading) ...[
                    StorageVideosSection(
                      primaryGoal: _profile?.workoutGoal,
                      titleKey: 'dashboard_todays_workout',
                      trailing: GestureDetector(
                        onTap: _openWorkoutPlan,
                        child: Text(
                          context.tr('dashboard_adjust_plan'),
                          style: const TextStyle(
                            fontSize: 11,
                            color: DashboardColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],

                  // --- Today's Meals Section ---
                  _buildTodayMealsSection(mealPlanProvider),
                  const SizedBox(height: 24),

                  // --- Water Intake Section ---
                  _buildWaterIntakeSection(),
                  const SizedBox(height: 24),

                  // --- Weekly Activity Section ---
                  _buildWeeklyActivitySection(),
                  const SizedBox(height: 24),

                ],
              ),
            ),

            // --- Floating Bottom Navigation Bar ---
            Positioned(
              left: 20,
              right: 20,
              bottom: 16,
              child: _buildBottomNavigationBar(),
            ),
          ],
        ),
      ),
    );
  }

  // Greeting that matches the time of day: morning (5–11), afternoon (12–16),
  // evening/night otherwise.
  String _greetingKey() {
    final hour = DateTime.now().hour;
    if (hour >= 5 && hour < 12) return 'dashboard_greeting_morning';
    if (hour >= 12 && hour < 17) return 'dashboard_greeting_afternoon';
    return 'dashboard_greeting_evening';
  }

  // Header Widget
  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr(_greetingKey()),
              style: const TextStyle(
                fontSize: 12,
                color: DashboardColors.textSecondary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _profile?.name ?? "Sarah",
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: DashboardColors.textPrimary,
              ),
            ),
          ],
        ),
        CircleAvatar(
          radius: 20,
          backgroundColor: Colors.white,
          backgroundImage: AssetImage(
            _profile?.gender == Gender.female
                ? 'assets/girl.png'
                : 'assets/boy.png',
          ),
        ),
      ],
    );
  }

  // Streak Banner Widget — a day counts once the user logs a meal or plays
  // a workout set; the streak survives until the end of today.
  Widget _buildStreakCard() {
    final activeDays = {
      ...context.watch<WorkoutProgressProvider>().workoutDates,
      ...context.watch<MealLogProvider>().loggedDates,
    };
    final streak = WorkoutProgressProvider.streakEndingToday(activeDays);
    final best = WorkoutProgressProvider.longestStreak(activeDays);
    final daysToRecord = best - streak + 1;
    final String subtitle;
    if (streak == 0) {
      subtitle = context.tr('dashboard_streak_start');
    } else if (streak >= best) {
      subtitle = context.tr('dashboard_streak_record');
    } else if (daysToRecord == 1) {
      subtitle = context.tr('dashboard_streak_day_left');
    } else {
      subtitle = context.tr('dashboard_streak_days_left', {'n': '$daysToRecord'});
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: DashboardColors.cardWhite,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: DashboardColors.primaryDark,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.local_fire_department,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('dashboard_current_streak'),
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: DashboardColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  streak == 1
                      ? context.tr('dashboard_streak_day_one')
                      : context.tr('dashboard_streak_days', {'n': '$streak'}),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: DashboardColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 10,
                    color: DashboardColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF3EEDC),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              context.tr(streak == 0 ? 'dashboard_start_today' : 'dashboard_keep_it_up'),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: DashboardColors.primaryDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Active Program Widget — kcal is the calories burned from today's sets,
  // time is every exercise video × 12 sets × 10 s, and progress is the share
  // of those sets the user has played today.
  Widget _buildActiveProgramCard() {
    final workout = context.watch<WorkoutProgressProvider>();
    final weights = context.watch<WeightLogProvider>();
    final bodyWeight = weights.latestWeight ?? _profile?.currentWeightKg ?? 70;
    final burnedKcal =
        WorkoutProgressProvider.kcalForSets(workout.setsPlayed, bodyWeight);
    final percent = (workout.progress * 100).round();
    // Actual time trained today (real elapsed time recorded during workouts,
    // including one in progress) — not a planned estimate.
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayMinutes = (workout.secondsBetween(
              todayStart,
              todayStart.add(const Duration(days: 1)),
            ) /
            60)
        .ceil();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DashboardColors.programDark,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  context.tr('dashboard_day_of', {
                    'day': '${workout.programDay}',
                    'total': '${WorkoutProgressProvider.programDays}',
                  }),
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: DashboardColors.primaryDark,
                  ),
                ),
              ),
              Text(
                context.tr('dashboard_active_program'),
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('dashboard_program_name'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.access_time_rounded,
                size: 14,
                color: DashboardColors.activeGreen,
              ),
              const SizedBox(width: 4),
              Text(
                context.tr('dashboard_minutes_short', {
                  'n': '$todayMinutes',
                }),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: DashboardColors.activeGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.local_fire_department_outlined,
                size: 14,
                color: DashboardColors.activeGreen,
              ),
              const SizedBox(width: 4),
              Text(
                context.tr('dashboard_kcal_value', {'kcal': '$burnedKcal'}),
                style: const TextStyle(
                  fontSize: 11,
                  color: DashboardColors.activeGreen,
                ),
              ),
              const SizedBox(width: 12),
              const Icon(
                Icons.repeat_rounded,
                size: 14,
                color: DashboardColors.activeGreen,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  context.tr('dashboard_sets_played', {
                    'done': '${workout.setsPlayed.clamp(0, workout.totalSets)}',
                    'total': '${workout.totalSets}',
                  }),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: DashboardColors.activeGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.tr('dashboard_program_progress'),
                style: const TextStyle(fontSize: 10, color: Colors.white70),
              ),
              Text(
                "$percent%",
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: workout.progress,
              minHeight: 5,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(
                DashboardColors.activeGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const List<String> _weekdayKeys = [
    'weekday_mon',
    'weekday_tue',
    'weekday_wed',
    'weekday_thu',
    'weekday_fri',
    'weekday_sat',
    'weekday_sun',
  ];

  String _weekdayLabel(int weekday) => context.tr(_weekdayKeys[weekday - 1]);

  void _openWorkoutPlan() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => WorkoutPlanScreen(profile: _profile)),
    );
  }

  // Today's Meals Section
  Widget _buildTodayMealsSection(MealPlanProvider provider) {
    return Column(
      children: [
        Row(
          children: [
            Text(
              context.tr('dashboard_todays_meals'),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: DashboardColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildMealsBody(provider),
      ],
    );
  }

  Widget _buildMealsBody(MealPlanProvider provider) {
    switch (provider.planState) {
      case LoadState.loading:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Center(
            child: Column(
              children: [
                const CircularProgressIndicator(
                  color: DashboardColors.primaryDark,
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('dashboard_designing_meals'),
                  style: const TextStyle(
                    fontSize: 11,
                    color: DashboardColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        );
      case LoadState.error:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            children: [
              Text(
                provider.errorMessage ??
                    context.tr('dashboard_meals_generate_error'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  color: DashboardColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  if (provider.profile != null) {
                    provider.submitProfileAndGenerate(provider.profile!);
                  }
                },
                child: Text(context.tr('common_retry')),
              ),
            ],
          ),
        );
      case LoadState.success:
        if (provider.meals.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              context.tr('dashboard_no_meals_generated'),
              style: const TextStyle(
                fontSize: 11,
                color: DashboardColors.textSecondary,
              ),
            ),
          );
        }
        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: provider.meals.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) =>
              _DashboardMealTile(meal: provider.meals[index], index: index),
        );
      case LoadState.idle:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            context.tr('dashboard_no_meal_plan_yet'),
            style: const TextStyle(
              fontSize: 11,
              color: DashboardColors.textSecondary,
            ),
          ),
        );
    }
  }

  // --- Water Intake Component — backed by WaterIntakeProvider so it's ---
  // --- shared with (and persisted for) the Report screen.            ---
  Widget _buildWaterIntakeSection() {
    return Consumer<WaterIntakeProvider>(
      builder: (context, water, _) {
        final target = water.targetGlasses;
        final glasses = water.glasses;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: DashboardColors.cardWhite,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.tr('dashboard_water_intake'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: DashboardColors.textPrimary,
                    ),
                  ),
                  Text(
                    context.tr('dashboard_glasses_count', {
                      'glasses': '$glasses',
                      'target': '$target',
                    }),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: DashboardColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Water Glasses Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(target, (index) {
                  final isFilled = index < glasses;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => water.setGlasses(index + 1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        height: 30,
                        decoration: BoxDecoration(
                          color: isFilled
                              ? DashboardColors.waterBlue
                              : DashboardColors.emptyGrey,
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),

              // Add / Remove Control Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.tr('dashboard_ml_consumed', {
                      'ml': '${glasses * 250}',
                    }),
                    style: const TextStyle(
                      fontSize: 11,
                      color: DashboardColors.textSecondary,
                    ),
                  ),
                  GestureDetector(
                    onTap: water.addGlass,
                    child: Text(
                      context.tr('dashboard_add_glass'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: DashboardColors.waterBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // Weekly Activity Section — real calories burned per day this week, from
  // the recorded workout sessions, so it updates as soon as the user finishes
  // a workout. Body weight comes from the latest weigh-in, else the profile.
  Widget _buildWeeklyActivitySection() {
    final workouts = context.watch<WorkoutProgressProvider>();
    final weights = context.watch<WeightLogProvider>();
    final bodyWeight =
        weights.latestWeight ?? _profile?.currentWeightKg ?? 70;

    final now = DateTime.now();
    // Monday → Sunday of the current calendar week.
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    final weekDays = List.generate(
      7,
      (i) => DateTime(monday.year, monday.month, monday.day + i),
    );

    // Calories burned each day, from the sets completed that day. Today uses
    // the live set counter (which ticks up as each set is finished); earlier
    // days come from their recorded sessions.
    final todayKey = WorkoutProgressProvider.dateKey(now);
    final kcalPerDay = weekDays.map((day) {
      final key = WorkoutProgressProvider.dateKey(day);
      final sets = key == todayKey
          ? workouts.setsPlayed
          : workouts.sessions
              .where((s) => s.date == key)
              .fold<int>(0, (sum, s) => sum + s.sets);
      return WorkoutProgressProvider.kcalForSets(sets, bodyWeight);
    }).toList();

    final maxKcal = kcalPerDay.fold<int>(0, (m, k) => k > m ? k : m);
    final burnedDays = kcalPerDay.where((k) => k > 0).toList();
    final avgKcal = burnedDays.isEmpty
        ? 0
        : (burnedDays.reduce((a, b) => a + b) / burnedDays.length).round();
    final todayWeekday = now.weekday;

    const minBar = 6.0;
    const maxBar = 100.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DashboardColors.cardWhite,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('dashboard_weekly_activity'),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: DashboardColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            burnedDays.isEmpty
                ? context.tr('dashboard_no_activity_yet')
                : context.tr('dashboard_avg_kcal_burn_value', {
                    'avg': '$avgKcal',
                  }),
            style: const TextStyle(
              fontSize: 10,
              color: DashboardColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 126,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(7, (index) {
                final isHighlight = index + 1 == todayWeekday;
                final kcal = kcalPerDay[index];
                final height = maxKcal == 0
                    ? minBar
                    : minBar + (kcal / maxKcal) * (maxBar - minBar);
                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      width: 10,
                      height: height,
                      decoration: BoxDecoration(
                        color: isHighlight
                            ? DashboardColors.activeGreen
                            : DashboardColors.barIdle,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _weekdayLabel(index + 1),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: isHighlight
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: isHighlight
                            ? DashboardColors.textPrimary
                            : DashboardColors.textSecondary,
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
    return AppBottomNavBar(currentTab: AppTab.home, profile: _profile);
  }
}

String _dashboardMealCategoryLabel(BuildContext context, int index) {
  const keys = ['meal_breakfast', 'meal_lunch', 'meal_dinner'];
  if (index < keys.length) return context.tr(keys[index]);
  return context.tr('meal_snack_n', {'n': '${index - keys.length + 1}'});
}

class _DashboardMealTile extends StatefulWidget {
  final Meal meal;
  final int index;

  const _DashboardMealTile({required this.meal, required this.index});

  @override
  State<_DashboardMealTile> createState() => _DashboardMealTileState();
}

class _DashboardMealTileState extends State<_DashboardMealTile> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<MealPlanProvider>().ensureImageForMeal(widget.meal);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MealPlanProvider>();
    final meal = provider.currentMeal(widget.meal);
    final imageState = provider.imageStates[meal.cacheKey] ?? LoadState.idle;

    return GestureDetector(
      onTap: _openRecipe,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: DashboardColors.cardWhite,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 52,
                height: 52,
                child: _buildImage(context, meal, imageState),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _dashboardMealCategoryLabel(context, widget.index),
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: DashboardColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.meal.name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: DashboardColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "${widget.meal.calories} kcal",
                    style: const TextStyle(
                      fontSize: 10,
                      color: DashboardColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: _openRecipe,
              style: IconButton.styleFrom(
                backgroundColor: DashboardColors.background,
                side: const BorderSide(color: Colors.black12),
                minimumSize: const Size(32, 32),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(
                Icons.chevron_right_rounded,
                color: DashboardColors.primaryDark,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openRecipe() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MealDetailScreen(
          meal: context.read<MealPlanProvider>().currentMeal(widget.meal),
          categoryLabel: _dashboardMealCategoryLabel(context, widget.index),
        ),
      ),
    );
  }

  Widget _buildImage(BuildContext context, Meal meal, LoadState state) {
    debugPrint(
      '[MealImage] tile ${meal.cacheKey}: state=$state path=${meal.imagePath}',
    );
    if (meal.imagePath != null) {
      return Image.file(
        File(meal.imagePath!),
        fit: BoxFit.cover,
        width: 52,
        height: 52,
        // Decode at thumbnail size instead of the full generated image.
        cacheWidth: (52 * MediaQuery.devicePixelRatioOf(context)).round(),
        // An unreadable file would otherwise render as an empty box.
        errorBuilder: (context, error, _) {
          debugPrint(
            '[MealImage] tile ${meal.cacheKey}: decode FAILED for '
            '${meal.imagePath}: $error',
          );
          return _retryBox(
            () => context.read<MealPlanProvider>().retryImage(meal),
          );
        },
      );
    }
    if (state == LoadState.error) {
      return _retryBox(
        () => context.read<MealPlanProvider>().ensureImageForMeal(meal),
      );
    }
    if (state == LoadState.idle) {
      // Not requested yet for this meal instance (e.g. the list was reloaded).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<MealPlanProvider>().ensureImageForMeal(meal);
      });
    }
    return Container(
      color: DashboardColors.background,
      child: const Center(
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _retryBox(VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        color: DashboardColors.background,
        child: const Icon(
          Icons.refresh,
          size: 18,
          color: DashboardColors.textSecondary,
        ),
      ),
    );
  }
}
