import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_core/firebase_core.dart';
import 'package:google_fonts/google_fonts.dart';
import 'features/meal_plan/data/datasources/meal_remote_data_source.dart';
import 'features/meal_plan/data/repositories/meal_repository_impl.dart';
import 'features/meal_plan/domain/repositories/meal_repository.dart';
import 'features/meal_plan/presentation/providers/meal_plan_provider.dart';
import 'features/meal_plan/presentation/providers/weekly_meal_plan_provider.dart';
import 'features/exercises/data/datasources/exercise_local_data_source.dart';
import 'features/exercises/data/datasources/exercise_remote_data_source.dart';
import 'features/exercises/data/repositories/exercise_repository_impl.dart';
import 'features/exercises/domain/repositories/exercise_repository.dart';
import 'features/coach/data/datasources/coach_remote_data_source.dart';
import 'features/coach/data/repositories/coach_repository_impl.dart';
import 'features/coach/domain/repositories/coach_repository.dart';
import 'features/profile/presentation/providers/profile_provider.dart';
import 'features/tracking/presentation/providers/meal_log_provider.dart';
import 'features/tracking/presentation/providers/water_intake_provider.dart';
import 'features/tracking/presentation/providers/weight_log_provider.dart';
import 'features/tracking/presentation/providers/workout_progress_provider.dart';
import 'core/constants/app_colors.dart';
import 'core/localization/app_localizations.dart';
import 'core/localization/locale_provider.dart';
import 'core/notifications/notification_service.dart';
import 'ads/ad_free_session.dart';
import 'ads/app_open_ad_manager.dart';
import 'ads/ads_bootstrap.dart';
import 'app_launcher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await NotificationService().init();
  await AdFreeSession.instance.load();
  await AdsBootstrap.ensureInitialized();
  AppOpenAdManager.instance.start();

  final client = http.Client();

  final mealRemoteDataSource = MealRemoteDataSourceImpl(client: client);
  final mealRepository = MealRepositoryImpl(remoteDataSource: mealRemoteDataSource);

  final exerciseLocalDataSource = ExerciseLocalDataSourceImpl();
  final exerciseRemoteDataSource = ExerciseRemoteDataSourceImpl();
  final exerciseRepository = ExerciseRepositoryImpl(
    localDataSource: exerciseLocalDataSource,
    remoteDataSource: exerciseRemoteDataSource,
  );

  final coachRemoteDataSource = CoachRemoteDataSourceImpl(client: client);
  final coachRepository = CoachRepositoryImpl(remoteDataSource: coachRemoteDataSource);

  runApp(
    MultiProvider(
      providers: [
        Provider<MealRepository>.value(value: mealRepository),
        Provider<ExerciseRepository>.value(value: exerciseRepository),
        Provider<CoachRepository>.value(value: coachRepository),
        ChangeNotifierProvider(
          create: (_) => ProfileProvider(),
        ),
        ChangeNotifierProvider(
          create: (_) => MealPlanProvider(repository: mealRepository),
        ),
        ChangeNotifierProvider(
          create: (_) => WeeklyMealPlanProvider(repository: mealRepository),
        ),
        ChangeNotifierProvider(
          create: (_) => WaterIntakeProvider()..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => WeightLogProvider()..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => WorkoutProgressProvider()..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => MealLogProvider()..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => LocaleProvider()..load(),
        ),
      ],
      child: const MealPlannerApp(),
    ),
  );
}

class MealPlannerApp extends StatelessWidget {
  const MealPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleProvider>().locale;

    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).t('app_title'),
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('es'), Locale('fr'), Locale('de'), Locale('hi')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
          surface: AppColors.component,
        ),
        scaffoldBackgroundColor: AppColors.background,
        useMaterial3: true,
        textTheme: GoogleFonts.manropeTextTheme(),
        primaryTextTheme: GoogleFonts.manropeTextTheme(),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
        ),
      ),
      home: const AppLauncher(),
    );
  }
}
