enum Gender { male, female, other }

enum Goal { gain, lose, maintain }

enum ActivityLevel { sedentary, light, moderate, active, veryActive }

enum EatingPreference {
  none,
  vegetarian,
  vegan,
  halal,
  keto,
  lowCarb,
  highProtein,
}

class UserProfile {
  final String? name;
  final String country;
  final int age;
  final Gender gender;
  final double heightCm;
  final double currentWeightKg;
  final double? targetWeightKg;
  final Goal goal;
  final ActivityLevel activityLevel;
  final EatingPreference eatingPreference;
  final List<String> allergies;
  final int mealsPerDay;
  final String? bodyShape;
  final int? workoutDaysPerWeek;
  final String? fitnessLevel;
  final List<String> considerations;
  final String? eatingStyle;
  final List<String> dietaryConsiderations;
  final List<String> ingredientLikes;
  final String? eatingHabits;
  final String? primaryGoal;
  final List<String> focusAreas;
  final String? improvementGoal;
  final String? targetBodyShape;
  final double? targetBodyFat;

  /// Weekdays the user keeps as rest days (1 = Monday … 7 = Sunday).
  /// Defaults to Wednesday and Sunday.
  final List<int> restDays;

  UserProfile({
    this.name,
    required this.country,
    required this.age,
    required this.gender,
    required this.heightCm,
    required this.currentWeightKg,
    this.targetWeightKg,
    required this.goal,
    required this.activityLevel,
    required this.eatingPreference,
    this.allergies = const [],
    this.mealsPerDay = 3,
    this.bodyShape,
    this.workoutDaysPerWeek,
    this.fitnessLevel,
    this.considerations = const [],
    this.eatingStyle,
    this.dietaryConsiderations = const [],
    this.ingredientLikes = const [],
    this.eatingHabits,
    this.primaryGoal,
    this.focusAreas = const [],
    this.improvementGoal,
    this.targetBodyShape,
    this.targetBodyFat,
    this.restDays = const [DateTime.wednesday, DateTime.sunday],
  });

  /// Primary-goal id matching [goal] ('weight_loss', 'weight_gain',
  /// 'muscle_gain', 'maintain_weight'). Keeps 'muscle_gain' when [goal] is
  /// still gain.
  static String primaryGoalFor(Goal goal, String? current) {
    switch (goal) {
      case Goal.lose:
        return 'weight_loss';
      case Goal.gain:
        return current == 'muscle_gain' ? 'muscle_gain' : 'weight_gain';
      case Goal.maintain:
        return 'maintain_weight';
    }
  }

  /// The goal that picks workouts/exercises everywhere in the app. It always
  /// follows the user's current [goal] (which Profile Settings and Report
  /// edit), so a stale onboarding [primaryGoal] can't keep showing the old
  /// goal's exercises.
  String get workoutGoal => primaryGoalFor(goal, primaryGoal);

  Map<String, dynamic> toJson() => {
        'name': name,
        'country': country,
        'age': age,
        'gender': gender.name,
        'heightCm': heightCm,
        'currentWeightKg': currentWeightKg,
        'targetWeightKg': targetWeightKg,
        'goal': goal.name,
        'activityLevel': activityLevel.name,
        'eatingPreference': eatingPreference.name,
        'allergies': allergies,
        'mealsPerDay': mealsPerDay,
        'bodyShape': bodyShape,
        'workoutDaysPerWeek': workoutDaysPerWeek,
        'fitnessLevel': fitnessLevel,
        'considerations': considerations,
        'eatingStyle': eatingStyle,
        'dietaryConsiderations': dietaryConsiderations,
        'ingredientLikes': ingredientLikes,
        'eatingHabits': eatingHabits,
        'primaryGoal': primaryGoal,
        'focusAreas': focusAreas,
        'improvementGoal': improvementGoal,
        'targetBodyShape': targetBodyShape,
        'targetBodyFat': targetBodyFat,
        'restDays': restDays,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        name: json['name'],
        country: json['country'] ?? '',
        age: json['age'] ?? 0,
        gender: Gender.values.byName(json['gender'] ?? 'male'),
        heightCm: (json['heightCm'] as num?)?.toDouble() ?? 0.0,
        currentWeightKg: (json['currentWeightKg'] as num?)?.toDouble() ?? 0.0,
        targetWeightKg: json['targetWeightKg'] != null
            ? (json['targetWeightKg'] as num).toDouble()
            : null,
        goal: Goal.values.byName(json['goal'] ?? 'maintain'),
        activityLevel: ActivityLevel.values.byName(json['activityLevel'] ?? 'moderate'),
        eatingPreference:
            EatingPreference.values.byName(json['eatingPreference'] ?? 'none'),
        allergies: List<String>.from(json['allergies'] ?? []),
        mealsPerDay: json['mealsPerDay'] ?? 3,
        bodyShape: json['bodyShape'],
        workoutDaysPerWeek: json['workoutDaysPerWeek'],
        fitnessLevel: json['fitnessLevel'],
        considerations: List<String>.from(json['considerations'] ?? []),
        eatingStyle: json['eatingStyle'],
        dietaryConsiderations: List<String>.from(json['dietaryConsiderations'] ?? []),
        ingredientLikes: List<String>.from(json['ingredientLikes'] ?? []),
        eatingHabits: json['eatingHabits'],
        primaryGoal: json['primaryGoal'],
        focusAreas: List<String>.from(json['focusAreas'] ?? []),
        improvementGoal: json['improvementGoal'],
        targetBodyShape: json['targetBodyShape'],
        targetBodyFat: (json['targetBodyFat'] as num?)?.toDouble(),
        restDays: json['restDays'] != null
            ? List<int>.from((json['restDays'] as List).map((e) => (e as num).toInt()))
            : const [DateTime.wednesday, DateTime.sunday],
      );
}
