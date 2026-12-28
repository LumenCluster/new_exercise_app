import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:untitled/core/localization/app_localizations.dart';
import '../../tracking/presentation/providers/workout_progress_provider.dart';
import '../../tracking/presentation/providers/weight_log_provider.dart';
import '../domain/entities/workout_video.dart';
import 'widgets/exercise_video_player.dart';
import '../../../../ads/interstitial_ad_manager.dart';

// --- Colors ---
// Values from the Figma "active-workout-session" frame (375:1007).
class AppColors {
  static const background = Color(0xFFF7F3E7);
  static const primaryDark = Color(0xFF15271B);
  static const activeGreen = Color(0xFF9BC63D);
  static const activeGreenText = Color(0xFF95C637);
  static const activeGreenBg = Color(0xFFEBF5DB);
  static const cardWhite = Colors.white;
  static const textPrimary = Color(0xFF1E293B);
  static const textSecondary = Color(0xFF64748B);
  static const border = Color(0xFFE2E8F0);
}

// =============================================================================
// 1. ACTIVE WORKOUT SCREEN (Left Image)
// =============================================================================
class ActiveWorkoutScreen extends StatefulWidget {
  /// Sets per exercise. One play-through of the video counts as one set.
  static const setsPerExercise = 12;

  /// Every exercise in the category, in playlist order.
  final List<WorkoutVideo> videos;

  /// Exercise to start with. The playlist starts here and wraps around, so
  /// every exercise in [videos] is still played once.
  final int startIndex;

  /// Header title (e.g. the goal name). Falls back to the program name.
  final String? title;

  const ActiveWorkoutScreen({
    super.key,
    required this.videos,
    this.startIndex = 0,
    this.title,
  }) : assert(videos.length > 0);

  @override
  State<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends State<ActiveWorkoutScreen> {
  static const _sets = ActiveWorkoutScreen.setsPerExercise;

  final _playerKey = GlobalKey<ExerciseVideoPlayerState>();
  late final List<WorkoutVideo> _playlist;
  int _index = 0;
  int _currentSet = 1;
  bool _paused = false;
  bool _finished = false;
  Duration _elapsed = Duration.zero;
  Timer? _timer;

  /// Target rest between sets, in seconds.
  static const _restSeconds = 1;

  /// Seconds left in the current rest; 0 when not resting. Starts after each
  /// completed set and counts down once per second (while not paused).
  int _restRemaining = 0;

  bool get _resting => _restRemaining > 0;

  // Session bookkeeping for the Report screen's workout history.
  late final WorkoutProgressProvider _progress;
  final DateTime _startedAt = DateTime.now();
  String _sessionTitle = '';
  int _setsThisSession = 0;
  bool _sessionRecorded = false;

  /// Exercises whose sets were all completed this session (skipped ones are
  /// not included), for the summary screen.
  final List<String> _completedThisSession = [];
  int _motivationBreakCount = 0;

  WorkoutVideo get _current => _playlist[_index];

  @override
  void initState() {
    super.initState();
    _progress = context.read<WorkoutProgressProvider>();
    InterstitialAdManager.instance.preload();
    final start = widget.startIndex.clamp(0, widget.videos.length - 1);
    _playlist = [
      ...widget.videos.sublist(start),
      ...widget.videos.sublist(0, start),
    ];
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_paused && mounted) {
        setState(() {
          _elapsed += const Duration(seconds: 1);
          if (_restRemaining > 0) _restRemaining--;
        });
        _progress.updateLiveSession(_startedAt, _elapsed.inSeconds);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sessionTitle = widget.title ?? context.tr('dashboard_program_name');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recordSession(); // user left mid-workout
    super.dispose();
  }

  void _playedSet() {
    _setsThisSession++;
    _progress.addSetPlayed();
  }

  /// Saves this visit as a workout session (once, and only if a set was
  /// played).
  void _recordSession() {
    if (_sessionRecorded) return;
    _sessionRecorded = true;
    _progress.recordSession(
      title: _sessionTitle,
      startedAt: _startedAt,
      // Real active time the player was open, excluding paused time (the timer
      // only advances _elapsed while not paused). Calories are estimated from
      // sets below, so they stay independent of this.
      durationSeconds: _elapsed.inSeconds,
      sets: _setsThisSession,
    );
  }

  /// Called by the player when the video plays through to the end. The video
  /// plays once and then stops: sets are counted only when the user taps
  /// "Complete Set", so a play-through neither counts a set nor replays.
  /// (Returning false — rather than passing a null callback — keeps the player
  /// from looping the clip forever.)
  bool _onVideoCompleted() => false;

  /// Counts the current set and moves on. The video is not replayed for the
  /// next set — the user advances at their own pace.
  /// Number of exercises completed between rests.
  static const _exercisesPerRest = 3;

  void _completeSet() {
    // Blocked while resting — the user must wait out the rest first.
    if (_resting) return;
    _playedSet();
    if (_currentSet < _sets) {
      setState(() => _currentSet++);
    } else {
      // All sets done (not skipped): mark it completed so it shows green in
      // the Exercise Library.
      final video = _playlist[_index];
      _completedThisSession.add(video.name);
      final progress = context.read<WorkoutProgressProvider>();
      // Unique key for this video (Plan/Dashboard lists), plus its name so
      // a library exercise with the same name matches too.
      progress.markExerciseCompleted(video.storagePath);
      progress.markExerciseCompleted(video.name);
      _goToNextExercise();
    }
  }

  /// Moves on to the next exercise (after 12 sets, or when skipped), or to
  /// the completion screen after the last one.
  void _goToNextExercise() {
    if (_finished) return;
    // Can't move on (or skip) while a rest is in progress.
    if (_resting) return;
    final completedIndex = _index + 1;

    if (_index + 1 < _playlist.length &&
        _motivationBreakEligible(completedIndex)) {
      void continueWorkout() {
        if (!mounted) return;
        InterstitialAdManager.instance.preload();
        _advanceToNextExercise(completedIndex);
      }

      if (_motivationBreakCount < 6) {
        _motivationBreakCount++;
        InterstitialAdManager.instance.maybeShow(
          onDismissed: continueWorkout,
        );
        return;
      }
    }

    _advanceToNextExercise(completedIndex);
  }

  bool _motivationBreakEligible(int completedIndex) {
    if (completedIndex == 1 || completedIndex == 2) return true;
    if (completedIndex == (_playlist.length / 2).ceil()) return true;
    if (completedIndex == _playlist.length - 1) return true;
    return false;
  }

  void _advanceToNextExercise(int completedIndex) {
    if (_index + 1 < _playlist.length) {
      setState(() {
        _index++;
        _currentSet = 1;
        // Rest after every 3 exercises, before the next one can be played.
        if (completedIndex % _exercisesPerRest == 0) {
          _restRemaining = _restSeconds;
        }
      });
    } else {
      _finished = true;
      _timer?.cancel();
      _recordSession();
      final bodyWeight =
          context.read<WeightLogProvider>().latestWeight ?? 70;
      void openCompletion() {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => WorkoutCompleteScreen(
              duration: Duration(seconds: _elapsed.inSeconds),
              setsCompleted: _setsThisSession,
              totalSets: _playlist.length * _sets,
              caloriesBurned:
                  WorkoutProgressProvider.kcalForSets(_setsThisSession, bodyWeight),
              completedExercises: List.of(_completedThisSession),
              totalExercises: _playlist.length,
            ),
          ),
        );
      }

      if (_motivationBreakCount < 6) {
        _motivationBreakCount++;
        InterstitialAdManager.instance.maybeShow(onDismissed: openCompletion);
      } else {
        openCompletion();
      }
    }
  }

  void _skipExercise() {
    if (_finished || _resting) return;
    _advanceToNextExercise(_index + 1);
  }

  void _togglePause() => setState(() => _paused = !_paused);

  String _formatElapsed() {
    final minutes = _elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (_elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final upNext = _playlist.sublist(_index + 1);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 24),
                    _buildProgressBar(),
                    const SizedBox(height: 24),
                    _buildActiveExerciseCard(),
                    if (upNext.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text(
                        context.tr('exercises_up_next'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final video in upNext) ...[
                        _buildUpNextTile(
                          video.name,
                          '$_sets ${context.tr('common_sets')}',
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ],
                ),
              ),
            ),
            _buildBottomControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        GestureDetector(
          onTap: () => Navigator.maybePop(context),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(Icons.chevron_left_rounded, size: 24, color: AppColors.textPrimary),
          ),
        ),
        Column(
          children: [
            Text(
              widget.title ?? context.tr('dashboard_program_name'),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.activeGreenBg,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.schedule_rounded, size: 14, color: AppColors.primaryDark),
                  const SizedBox(width: 6),
                  Text(
                    _formatElapsed(),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                  ),
                ],
              ),
            ),
          ],
        ),
        GestureDetector(
          onTap: _togglePause,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(
              _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              size: 20,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProgressBar() {
    final total = _playlist.length;
    final done = _index;
    final progress = done / total;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              context.tr('exercises_progress_completed', {'done': '$done', 'total': '$total'}),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            Text(
              '${(progress * 100).round()}%',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.activeGreenText,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 10,
            backgroundColor: AppColors.border,
            color: AppColors.activeGreen,
          ),
        ),
      ],
    );
  }

  Widget _buildActiveExerciseCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: const [BoxShadow(color: Color(0x080F172A), blurRadius: 12, offset: Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Video Container
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  height: 180,
                  width: double.infinity,
                  color: Colors.grey.shade300,
                  child: ExerciseVideoPlayer(
                    key: _playerKey,
                    videoStoragePath: _current.storagePath,
                    backgroundColor: AppColors.primaryDark,
                    accentColor: AppColors.activeGreen,
                    // Don't start on its own: a completed set's video should
                    // not replay when the screen or next set opens — the user
                    // presses play when they want to watch the demo.
                    autoPlay: false,
                    paused: _paused,
                    onPlaybackCompleted: _onVideoCompleted,
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primaryDark,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    context.tr('exercises_active_badge').toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              // While resting, cover the video so the next exercise can't be
              // played until the countdown finishes.
              if (_resting)
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: GestureDetector(
                      onTap: () {}, // swallow taps so playback can't start
                      child: Container(
                        color: AppColors.primaryDark.withValues(alpha: 0.92),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.timer_rounded, color: AppColors.activeGreen, size: 28),
                            const SizedBox(height: 6),
                            Text(
                              context.tr('exercises_resting'),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white70),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_restRemaining}s',
                              style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            _current.name,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
              children: [
                TextSpan(text: '${context.tr('exercises_set_prefix')} '),
                TextSpan(
                  text: '$_currentSet ${context.tr('exercises_of')} $_sets',
                  style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Target Rest Time Box
          Container(
            height: 88,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            decoration: BoxDecoration(
              color: AppColors.activeGreenBg,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: _resting ? AppColors.activeGreen : AppColors.primaryDark,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${_resting ? _restRemaining : _restSeconds}s',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 21),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr('exercises_target_rest_time'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        context.tr('exercises_rest_starts_hint'),
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpNextTile(String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 52,
              height: 52,
              color: Colors.grey.shade200,
              child: const Icon(Icons.fitness_center, size: 22, color: AppColors.primaryDark),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControls() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              onPressed: _resting ? null : _completeSet,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                disabledBackgroundColor: AppColors.textSecondary,
                shape: const StadiumBorder(),
                elevation: 6,
                shadowColor: const Color(0x2615271B),
              ),
              child: _resting
                  ? Text(
                      context.tr('exercises_resting_seconds', {'n': '$_restRemaining'}),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check, size: 18, color: Colors.white),
                        const SizedBox(width: 10),
                        Text(
                          context.tr('exercises_complete_set'),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: _resting ? null : _skipExercise,
            child: Text(
              context.tr('exercises_skip_exercise'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: _resting ? AppColors.border : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 2. WORKOUT COMPLETE SCREEN (Right Image)
// =============================================================================
class WorkoutCompleteScreen extends StatelessWidget {
  /// Total wall-clock time spent in the workout player.
  final Duration duration;

  /// Sets the user actually completed this session.
  final int setsCompleted;

  /// Sets the full workout contained (every exercise × setsPerExercise).
  final int totalSets;

  /// Calories burned, derived from [setsCompleted].
  final int caloriesBurned;

  /// Names of the exercises actually completed (all sets done), in order.
  final List<String> completedExercises;

  /// Number of exercises in the whole workout.
  final int totalExercises;

  const WorkoutCompleteScreen({
    super.key,
    this.duration = Duration.zero,
    this.setsCompleted = 0,
    this.totalSets = 0,
    this.caloriesBurned = 0,
    this.completedExercises = const [],
    this.totalExercises = 0,
  });

  String _formatDuration() {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes}m ${seconds}s';
  }

  /// Opens the system share sheet with this workout's summary. Falls back to
  /// copying the text if no share target is available.
  Future<void> _shareSummary(BuildContext context) async {
    final message = context.tr('exercises_share_summary_message', {
      'duration': _formatDuration(),
      'kcal': '$caloriesBurned',
      'sets': '$setsCompleted',
      'total': '$totalSets',
      'reps': '${setsCompleted * WorkoutProgressProvider.repsPerSet}',
    });
    // iPad needs an anchor rect for the share popover.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: message,
          subject: context.tr('exercises_workout_complete_title'),
          sharePositionOrigin: origin,
        ),
      );
    } catch (e) {
      debugPrint('Share failed: $e');
      await Clipboard.setData(ClipboardData(text: message));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('settings_copied_toast'))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Reps aren't tracked per rep; estimate from the sets completed.
    final totalReps = setsCompleted * WorkoutProgressProvider.repsPerSet;
    // Each listed exercise ran for the standard number of sets.
    const setsPerExercise = ActiveWorkoutScreen.setsPerExercise;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    // Trophy Icon Container
                    Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE2F3CE),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          color: AppColors.activeGreen,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.emoji_events_rounded, color: AppColors.primaryDark, size: 28),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr('exercises_workout_complete_title'),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20.0),
                      child: Text(
                        context.tr('exercises_workout_complete_body', {'program': context.tr('dashboard_program_name')}),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, height: 1.3),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 2x2 Grid Stats
                    Row(
                      children: [
                        Expanded(child: _buildStatTile(context.tr('exercises_total_duration'), _formatDuration(), Icons.timer_outlined, const Color(0xFFEBF5DB), AppColors.activeGreen)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildStatTile(context.tr('exercises_calories_burned'), '$caloriesBurned kcal', Icons.local_fire_department_outlined, const Color(0xFFEBF5DB), AppColors.activeGreen)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _buildStatTile(context.tr('exercises_sets_completed'), context.tr('exercises_fraction', {'a': '$setsCompleted', 'b': '$totalSets'}), Icons.assignment_outlined, const Color(0xFFEBF5DB), AppColors.activeGreen)),
                        const SizedBox(width: 12),
                        Expanded(child: _buildStatTile(context.tr('exercises_total_reps'), '$totalReps ${context.tr('common_reps')}', Icons.refresh_rounded, const Color(0xFFEBF5DB), AppColors.activeGreen)),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Completed Exercises Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.tr('exercises_completed_exercises_title'),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                        ),
                        Text(
                          context.tr('exercises_count_of_count', {'a': '${completedExercises.length}', 'b': '${totalExercises > 0 ? totalExercises : completedExercises.length}'}),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.activeGreen),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    for (final name in completedExercises) ...[
                      _buildCompletedExerciseTile(
                        name,
                        '$setsPerExercise ${context.tr('common_sets')} • ${setsPerExercise * WorkoutProgressProvider.repsPerSet} ${context.tr('common_reps')}',
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
            _buildBottomControls(context),
          ],
        ),
      ),
    );
  }

  Widget _buildStatTile(String title, String value, IconData icon, Color iconBgColor, Color iconColor) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
            ],
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: iconBgColor, shape: BoxShape.circle),
              child: Icon(icon, size: 14, color: iconColor),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletedExerciseTile(String title, String details) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 38,
              height: 38,
              color: Colors.grey.shade200,
              child: const Icon(Icons.fitness_center, size: 18, color: AppColors.primaryDark),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  details,
                  style: const TextStyle(fontSize: 9, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              color: AppColors.activeGreen,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, size: 12, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomControls(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () {
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
                elevation: 0,
              ),
              child: Text(
                context.tr('common_done'),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => _shareSummary(context),
            child: Text(
              context.tr('exercises_share_summary'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}