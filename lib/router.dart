import 'package:flutter/material.dart';

import 'data/custom_food.dart';
import 'data/health_consent.dart';
import 'data/models.dart';
import 'screens/auth/cloud_consent_screen.dart';
import 'screens/auth/health_consent_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/password_screens.dart';
import 'screens/auth/sign_up_screen.dart';
import 'screens/diary/barcode_screen.dart';
import 'screens/food/custom_food_screen.dart';
import 'screens/food/food_detail_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/profile/goals_screen.dart';
import 'screens/profile/notifications_screen.dart';
import 'screens/profile/personal_info_screen.dart';
import 'screens/recipes/recipe_detail_screen.dart';
import 'screens/recipes/recipe_recommendation_screen.dart';
import 'screens/search/search_screen.dart';
import 'screens/settings/language_accessibility_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/setup/setup_activity_screen.dart';
import 'screens/setup/setup_age_screen.dart';
import 'screens/setup/setup_gender_screen.dart';
import 'screens/setup/setup_goal_screen.dart';
import 'screens/setup/setup_height_screen.dart';
import 'screens/setup/setup_result_screen.dart';
import 'screens/setup/setup_weight_screen.dart';
import 'screens/splash/splash_screen.dart';

class AppRoutes {
  AppRoutes._();

  static const splash = '/';
  static const onboarding = '/onboarding';
  static const signUp = '/sign-up';
  static const login = '/login';
  static const healthConsent = '/health-consent';
  static const setupGender = '/setup/gender';
  static const setupAge = '/setup/age';
  static const setupHeight = '/setup/height';
  static const setupWeight = '/setup/weight';
  static const setupActivity = '/setup/activity';
  static const setupGoal = '/setup/goal';
  static const setupResult = '/setup/result';
  static const main = '/main';
  static const search = '/search';
  static const barcode = '/barcode';
  static const foodDetail = '/food-detail';
  static const recipeDetail = '/recipe-detail';
  static const recipeRecommendations = '/recipes/recommendations';
  static const customFood = '/custom-food';
  static const personalInfo = '/profile/personal-info';
  static const goals = '/profile/goals';
  static const notifications = '/profile/notifications';
  static const forgotPassword = '/forgot-password';
  static const cloudConsent = '/cloud-consent';
  static const newPassword = '/new-password';
  static const settings = '/settings';
  static const languageAccessibility = '/settings/language-accessibility';

  static Map<String, WidgetBuilder> get routes => {
    splash: (_) => const SplashScreen(),
    onboarding: (_) => const OnboardingScreen(),
    signUp: (_) => const SignUpScreen(),
    login: (_) => const LoginScreen(),
    healthConsent: (_) => const HealthConsentScreen(),
    setupGender: (_) => const SetupGenderScreen(),
    setupAge: (_) => const SetupAgeScreen(),
    setupHeight: (_) => const SetupHeightScreen(),
    setupWeight: (_) => const SetupWeightScreen(),
    setupActivity: (_) => const SetupActivityScreen(),
    setupGoal: (_) => const SetupGoalScreen(),
    setupResult: (_) => const SetupResultScreen(),
    main: (_) => const MainShell(),
    search: (_) => const SearchScreen(),
    barcode: (_) => const BarcodeScreen(),
  };

  /// Routes that require arguments are pushed with [Navigator.push] and a
  /// [MaterialPageRoute] directly (see [pushFoodDetail], [pushRecipeDetail])
  /// rather than through the named-route table above.
  static Route<void> pushFoodDetail(
    FoodItem food, {
    DateTime? day,
    MealType? initialMeal,
    double initialAmount = 1,
    FoodLogSource source = FoodLogSource.catalog,
    String? sourceRef,
  }) {
    return MaterialPageRoute(
      settings: const RouteSettings(name: foodDetail),
      builder: (_) => FoodDetailScreen(
        food: food,
        initialAmount: initialAmount,
        day: day,
        initialMeal: initialMeal,
        source: source,
        sourceRef: sourceRef,
      ),
    );
  }

  /// Opens the "add your own food" form, optionally pre-filled with the
  /// search text or a scanned [barcode]; with [existing] it edits that food.
  static Route<void> pushCustomFood({
    String initialName = '',
    String? barcode,
    DateTime? day,
    MealType? initialMeal,
    CustomFood? existing,
  }) {
    return MaterialPageRoute(
      settings: const RouteSettings(name: customFood),
      builder: (_) => CustomFoodScreen(
        initialName: initialName,
        barcode: barcode,
        day: day,
        initialMeal: initialMeal,
        existing: existing,
      ),
    );
  }

  /// Opens the food detail screen in edit mode for a diary entry.
  static Route<void> pushEditEntry(FoodLogEntry entry) {
    return MaterialPageRoute(
      settings: const RouteSettings(name: foodDetail),
      builder: (_) =>
          FoodDetailScreen(food: entry.asServingFood, editing: entry),
    );
  }

  /// Pushes the food search screen, optionally pre-targeting [initialMeal]
  /// (e.g. tapping "+" on the Diary's breakfast card) instead of always
  /// defaulting to whichever meal fits the current time of day.
  static Route<void> pushSearch({DateTime? day, MealType? initialMeal}) {
    return MaterialPageRoute(
      settings: const RouteSettings(name: search),
      builder: (_) => SearchScreen(day: day, initialMeal: initialMeal),
    );
  }

  static Route<void> pushBarcode({DateTime? day, MealType? initialMeal}) {
    return MaterialPageRoute(
      settings: const RouteSettings(name: barcode),
      builder: (_) => BarcodeScreen(day: day, initialMeal: initialMeal),
    );
  }

  static Route<void> pushLanguageAccessibility() {
    return MaterialPageRoute(
      settings: const RouteSettings(name: languageAccessibility),
      builder: (_) => const LanguageAccessibilityScreen(),
    );
  }

  static Route<void> pushRecipeRecommendations({
    DateTime? day,
    MealType? initialMeal,
    String initialQuery = '',
  }) => MaterialPageRoute(
    settings: const RouteSettings(name: recipeRecommendations),
    builder: (_) => RecipeRecommendationScreen(
      day: day,
      initialMeal: initialMeal,
      initialQuery: initialQuery,
    ),
  );

  static Route<void> pushRecipeDetail(
    Recipe recipe, {
    String? heroTag,
    DateTime? day,
    MealType? initialMeal,
    bool selectPortionBeforeLogging = false,
  }) {
    return MaterialPageRoute(
      settings: const RouteSettings(name: recipeDetail),
      builder: (_) => RecipeDetailScreen(
        recipe: recipe,
        heroTag: heroTag,
        day: day,
        initialMeal: initialMeal,
        selectPortionBeforeLogging: selectPortionBeforeLogging,
      ),
    );
  }

  static Route<void> pushPersonalInfo() => MaterialPageRoute(
    settings: const RouteSettings(name: personalInfo),
    builder: (_) => const PersonalInfoScreen(),
  );

  static Route<void> pushGoals() => MaterialPageRoute(
    settings: const RouteSettings(name: goals),
    builder: (_) => const GoalsScreen(),
  );

  static Route<void> pushNotifications() => MaterialPageRoute(
    settings: const RouteSettings(name: notifications),
    builder: (_) => const NotificationsScreen(),
  );

  /// Carries sign-up allergy answers in memory. The consent screen persists
  /// them only after the user explicitly agrees.
  static Route<void> pushHealthConsent({AllergyProfile? initialAllergies}) =>
      MaterialPageRoute(
        settings: const RouteSettings(name: healthConsent),
        builder: (_) => HealthConsentScreen(initialAllergies: initialAllergies),
      );

  static Route<void> pushForgotPassword({String initialEmail = ''}) =>
      MaterialPageRoute(
        settings: const RouteSettings(name: forgotPassword),
        builder: (_) => ForgotPasswordScreen(initialEmail: initialEmail),
      );

  /// Resolves to true when the cloud consent was given.
  static Route<bool> pushCloudConsent() => MaterialPageRoute<bool>(
    settings: const RouteSettings(name: cloudConsent),
    builder: (_) => const CloudConsentScreen(),
  );

  static Route<void> pushNewPassword() => MaterialPageRoute(
    settings: const RouteSettings(name: newPassword),
    builder: (_) => const NewPasswordScreen(),
  );

  static Route<void> pushSettings() {
    return MaterialPageRoute(
      settings: const RouteSettings(name: settings),
      builder: (_) => const SettingsScreen(),
    );
  }
}
