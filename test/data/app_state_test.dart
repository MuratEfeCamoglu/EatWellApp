import 'dart:async';

import 'package:denge/data/app_state.dart';
import 'package:denge/data/db/date_key.dart';
import 'package:denge/data/auth.dart';
import 'package:denge/data/custom_food.dart';
import 'package:denge/data/db/app_database.dart';
import 'package:denge/data/health_consent.dart';
import 'package:denge/data/models.dart';
import 'package:denge/data/reminders.dart';
import 'package:denge/data/sync/profile_snapshot.dart';
import 'package:drift/drift.dart' show QueryExecutor, QueryInterceptor, ApplyInterceptor;
import 'package:drift/native.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_auth_service.dart';
import '../helpers/fake_reminder_scheduler.dart';
import '../helpers/fake_sync_backend.dart';
import 'food_log_entry_test.dart' show menemen;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 10, 7, 12);
  });

  Future<AppState> loaded({AppDatabase? db, bool autoDispose = true}) async {
    final state = AppState.forTesting()..clock = () => now;
    if (autoDispose) addTearDown(state.dispose);
    await state.load(db: db);
    return state;
  }

  AppDatabase memoryDb() {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    return db;
  }

  for(final useDb in [true,false]){
    test('past entries stay on their day when copied, moved or undone (db=$useDb)',()async{
      final state=await loaded(db:useDb?memoryDb():null);
      final day=DateTime(2026,10,6);
      final today=await state.addFoodToMeal(MealType.lunch,menemen,1);
      final entry=await state.addFoodToMeal(MealType.breakfast,menemen,0.15,day:day,source:FoodLogSource.barcode,sourceRef:'3017620422003');
      expect(state.recentProducts.single.amount,0.15);
      final copy=await state.copyEntry(entry,MealType.snack);
      expect(copy.id,isNot(entry.id));
      expect(copy.date,'2026-10-06');
      expect(copy.sourceRef,entry.sourceRef);
      expect(copy.kcal,entry.kcal);
      expect(copy.proteinG,entry.proteinG);
      await state.updateEntry(entry.id,meal:MealType.dinner);
      final rows=await state.watchEntriesForDate(day).first;
      expect(rows.map((e)=>e.meal),unorderedEquals([MealType.dinner,MealType.snack]));
      expect(rows.every((e)=>e.amount==0.15),isTrue);
      await state.deleteEntry(copy.id);
      expect((await state.watchEntriesForDate(day).first).single.id,entry.id);
      await state.restoreEntry(copy.id);
      expect((await state.watchEntriesForDate(day).first).length,2);
      await expectLater(state.addFoodToMeal(MealType.dinner,menemen,1,day:DateTime(2026,10,8)),throwsArgumentError);
      expect(state.todayEntries.single.id,today.id);
    });
  }

  test('loads without a database (existing widget tests rely on this)',
      () async {
    final state = await loaded();
    expect(state.hasDatabase, isFalse);
    expect(state.storageError, isNull);
    expect(state.caloriesConsumedToday, 0);
  });

  test('attaches a database during load', () async {
    final state = await loaded(db: memoryDb());
    expect(state.hasDatabase, isTrue);
    expect(state.storageError, isNull);
  });

  group('diary', () {
    test('barcode grams retain original calorie basis after database reload',
        () async {
      final db = memoryDb();
      final first = await loaded(db: db, autoDispose: false);
      const spread = FoodItem(
        name: 'Nutella', brand: 'Ferrero', caloriesPer100g: 539,
        proteinG: 6.3, carbsG: 57.5, fatG: 30.9, portionSize: 15,
      );
      final entry = await first.addFoodToMeal(
        MealType.breakfast, spread, 0.15,
        source: FoodLogSource.barcode, sourceRef: '3017620422003',
      );
      expect(entry.kcal, 81);
      first.dispose();
      final second = await loaded(db: db);
      expect(second.recentProducts.single.food.portionSize, 15);
      await second.updateEntry(entry.id, amount: 1);
      expect(second.todayEntries.single.kcal, 539);
      await second.removeRecentProduct('3017620422003');
      expect(second.todayEntries.single.id, entry.id);
    });

    test('addFoodToMeal raises calories and macros (no database)', () async {
      final state = await loaded();
      await state.addFoodToMeal(MealType.breakfast, menemen, 2);
      expect(state.caloriesConsumedToday, 240);
      expect(state.proteinConsumedG, closeTo(13, 1e-9));
      expect(state.todayEntries, hasLength(1));
    });

    test('addFoodToMeal raises calories and is still there after reload',
        () async {
      final db = memoryDb();
      final first = await loaded(db: db, autoDispose: false);
      await first.addFoodToMeal(MealType.breakfast, menemen, 1);
      await first.addFoodToMeal(MealType.dinner, menemen, 0.5);
      expect(first.caloriesConsumedToday, 180);
      first.dispose();

      final second = await loaded(db: db);
      expect(second.caloriesConsumedToday, 180);
      expect(second.todayEntries.map((e) => e.meal),
          [MealType.breakfast, MealType.dinner]);
    });

    test('todaysMeals keeps its legacy shape', () async {
      final state = await loaded(db: memoryDb());
      expect(state.todaysMeals, hasLength(4));
      expect(state.todaysMeals.every((m) => !m.logged), isTrue);
      expect(state.todaysMeals.first.title, 'Kahvaltı');

      await state.addFoodToMeal(MealType.breakfast, menemen, 1);
      await state.addFoodToMeal(
          MealType.breakfast,
          const FoodItem(
              name: 'Simit', brand: '', caloriesPer100g: 280,
              proteinG: 9, carbsG: 55, fatG: 3),
          1);
      final breakfast =
          state.todaysMeals.firstWhere((m) => m.type == MealType.breakfast);
      expect(breakfast.logged, isTrue);
      expect(breakfast.description, 'Menemen, Simit');
      expect(breakfast.calories, 400);
      expect(state.hasLoggedFoodToday, isTrue);
    });

    test('entries from yesterday are not counted today', () async {
      final db = memoryDb();
      now = DateTime(2026, 10, 6, 22);
      final yesterday = await loaded(db: db, autoDispose: false);
      await yesterday.addFoodToMeal(MealType.dinner, menemen, 1);
      yesterday.dispose();

      now = DateTime(2026, 10, 7, 8);
      final today = await loaded(db: db);
      expect(today.caloriesConsumedToday, 0);
      final past =
          await today.watchEntriesForDate(DateTime(2026, 10, 6)).first;
      expect(past, hasLength(1));
    });

    test('rolls over to the new day when the app stays open past midnight',
        () async {
      now = DateTime(2026, 10, 7, 23, 50);
      final state = await loaded(db: memoryDb());
      await state.addFoodToMeal(MealType.snack, menemen, 1);
      expect(state.caloriesConsumedToday, 120);

      now = DateTime(2026, 10, 8, 0, 5);
      await state.rollOverDayIfNeeded();
      expect(state.caloriesConsumedToday, 0);

      await state.addFoodToMeal(MealType.breakfast, menemen, 1);
      expect(state.todayEntries.single.date, '2026-10-08');
    });
  });

  group('edit diary', () {
    for (final withDb in [true, false]) {
      final label = withDb ? 'database' : 'in memory';

      test('deleted entry leaves the totals, undo brings it back ($label)',
          () async {
        final state = await loaded(db: withDb ? memoryDb() : null);
        await state.addFoodToMeal(MealType.lunch, menemen, 1);
        await state.addFoodToMeal(MealType.lunch, menemen, 2);
        expect(state.caloriesConsumedToday, 360);

        final first = state.todayEntries.first;
        await state.deleteEntry(first.id);
        expect(state.caloriesConsumedToday, 240);
        expect(state.todayEntries, hasLength(1));

        await state.restoreEntry(first.id);
        expect(state.caloriesConsumedToday, 360);
        expect(state.todayEntries.first.id, first.id);
      });

      test('updating amount and meal rescales macros ($label)', () async {
        final state = await loaded(db: withDb ? memoryDb() : null);
        await state.addFoodToMeal(MealType.lunch, menemen, 1);
        final id = state.todayEntries.single.id;

        await state.updateEntry(id, amount: 1.5, meal: MealType.dinner);
        final e = state.todayEntries.single;
        expect(e.amount, 1.5);
        expect(e.meal, MealType.dinner);
        expect(e.kcal, 180);
        expect(state.proteinConsumedG, closeTo(9.75, 1e-9));
        expect(state.todaySummary.meal(MealType.lunch).entries, isEmpty);
      });
    }
  });

  group('water', () {
    test('survives a reload and a new day starts at 0', () async {
      final db = memoryDb();
      final first = await loaded(db: db, autoDispose: false);
      expect(first.waterGoalMl, 2500);
      await first.setWaterGlasses(11);
      await first.setWaterGoalMl(2300);
      expect(first.waterIntakeMl, 2750);
      first.dispose();

      final second = await loaded(db: db, autoDispose: false);
      expect(second.waterGlasses, 11);
      expect(second.waterGoalMl, 2300);

      now = DateTime(2026, 10, 8, 0, 10);
      await second.adjustWaterGlasses(1);
      expect(second.waterGlasses, 1, reason: 'the new day starts at zero');
      expect(second.waterGoalMl, 2300);
      second.dispose();

      now = DateTime(2026, 10, 7, 18);
      final back = await loaded(db: db);
      expect(back.waterGlasses, 11, reason: 'the old day is untouched');
    });

    test('intake uses storage limits instead of the chosen goal', () async {
      final state = await loaded(db: memoryDb());
      await state.setWaterGlasses(99);
      expect(state.waterGlasses, 50);
      await state.setWaterGlasses(-3);
      expect(state.waterGlasses, 0);
    });
  });

  group('weight', () {
    test('logWeight persists and updates the profile weight', () async {
      SharedPreferences.setMockInitialValues({
        'setup_complete': true,
        'user_weight': 80.0,
        'weight_history_migrated': true,
      });
      final db = memoryDb();
      final first = await loaded(db: db, autoDispose: false);
      await first.logWeight(79.2);
      expect(first.user.weightKg, 79.2);
      first.dispose();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getDouble('user_weight'), 79.2);

      final second = await loaded(db: db);
      expect(second.weightHistory.map((e) => e.kg), [79.2]);
      expect(second.user.weightKg, 79.2);
    });

    test('completeSetup records the setup weight as the first entry',
        () async {
      final db = memoryDb();
      final state = await loaded(db: db);
      state.draft.weightKg = 66;
      await state.completeSetup();
      expect(state.weightHistory.map((e) => e.kg), [66]);
      expect((await db.weightDao.history()).single.kg, 66);
      expect(state.weightHistory.single.date, now);
    });

    test('existing users get their profile weight migrated exactly once',
        () async {
      SharedPreferences.setMockInitialValues({
        'setup_complete': true,
        'user_weight': 82.5,
      });
      final db = memoryDb();
      final first = await loaded(db: db, autoDispose: false);
      expect(first.weightHistory.map((e) => e.kg), [82.5]);
      first.dispose();

      // A second launch must not add another copy.
      final second = await loaded(db: db);
      expect(second.weightHistory, hasLength(1));
      final rows = await db.weightDao.history();
      expect(rows.single.date, '2026-10-07');
    });

    test('migration does not run before setup is complete', () async {
      final db = memoryDb();
      await loaded(db: db);
      expect(await db.weightDao.history(), isEmpty);
    });
  });

  group('streak', () {
    test('counts consecutive logged days and ignores the old pref',
        () async {
      SharedPreferences.setMockInitialValues({'user_streak': 42});
      final db = memoryDb();
      for (final day in [4, 5, 6]) {
        now = DateTime(2026, 10, day, 12);
        final s = await loaded(db: db, autoDispose: false);
        await s.addFoodToMeal(MealType.lunch, menemen, 1);
        s.dispose();
      }

      now = DateTime(2026, 10, 7, 8);
      final state = await loaded(db: db);
      expect(state.streakDays, 3, reason: 'today not logged yet');
      expect(state.loggedDaysCount, 3);
      expect(state.hasFoodLogOn(DateTime(2026, 10, 6)), isTrue);
      expect(state.hasFoodLogOn(DateTime(2026, 10, 7)), isFalse);

      await state.addFoodToMeal(MealType.breakfast, menemen, 1);
      expect(state.streakDays, 4);
      expect(state.loggedDaysCount, 4);
      expect(state.hasFoodLogOn(DateTime(2026, 10, 7)), isTrue);

      await state.deleteEntry(state.todayEntries.single.id);
      expect(state.streakDays, 3);
      expect(state.hasFoodLogOn(DateTime(2026, 10, 7)), isFalse);
    });

    test('a skipped day resets the streak', () async {
      final db = memoryDb();
      now = DateTime(2026, 10, 4, 12);
      final s = await loaded(db: db, autoDispose: false);
      await s.addFoodToMeal(MealType.lunch, menemen, 1);
      s.dispose();

      now = DateTime(2026, 10, 6, 12);
      final state = await loaded(db: db);
      expect(state.streakDays, 0);
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      expect(state.streakDays, 1);
    });

    test('without a database only today counts', () async {
      final state = await loaded();
      expect(state.streakDays, 0);
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      expect(state.streakDays, 1);
      expect(state.loggedDaysCount, 1);
    });
  });

  group('custom foods', () {
    const draft = CustomFood(
      id: '',
      name: 'Annemin böreği',
      servingLabel: '1 dilim',
      kcalPerServing: 310,
      proteinG: 9,
      carbsG: 30,
      fatG: 17,
      category: FoodCategory.hamurIsi,
      barcode: '8690000000001',
    );

    for (final withDb in [true, false]) {
      final label = withDb ? 'database' : 'in memory';

      test('add, find by barcode, update and delete ($label)', () async {
        final state = await loaded(db: withDb ? memoryDb() : null);
        final saved = await state.addCustomFood(draft);
        expect(saved.id, isNotEmpty);
        expect(state.customFoods.map((f) => f.name), ['Annemin böreği']);
        expect(state.customFoodForBarcode('8690000000001')?.id, saved.id);
        expect(state.customFoodForBarcode('000'), isNull);

        await state.updateCustomFood(saved.copyWith(kcalPerServing: 300));
        expect(state.customFoods.single.kcalPerServing, 300);

        await state.deleteCustomFood(saved.id);
        expect(state.customFoods, isEmpty);
        expect(state.customFoodForBarcode('8690000000001'), isNull);
      });
    }

    test('saved foods are there after a reload and can be logged', () async {
      final db = memoryDb();
      final first = await loaded(db: db, autoDispose: false);
      final saved = await first.addCustomFood(draft);
      first.dispose();

      final second = await loaded(db: db);
      expect(second.customFoods.single.id, saved.id);
      await second.addFoodToMeal(
          MealType.lunch, second.customFoods.single.asFoodItem, 1,
          source: FoodLogSource.custom, sourceRef: saved.id);
      expect(second.caloriesConsumedToday, 310);
      expect(second.todayEntries.single.sourceRef, saved.id);
    });
  });

  group('data management', () {
    test('deleteAllData empties every table and returns to first launch',
        () async {
      SharedPreferences.setMockInitialValues({
        'setup_complete': true,
        'user_name': 'Ayşe',
        'user_weight': 70.0,
        'theme_mode': 'dark',
        'favorite_recipes': ['Mercimek çorbası'],
        'consent_version': '1',
        'consent_at': '2026-10-01T10:00:00.000',
      });
      final db = memoryDb();
      final state = await loaded(db: db);
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      await state.setWaterGlasses(5);
      await state.setWaterGoalMl(1800);
      await state.logWeight(69.5);
      await state.addCustomFood(const CustomFood(
          id: '', name: 'Börek', servingLabel: '1', kcalPerServing: 300,
          proteinG: 0, carbsG: 0, fatG: 0, category: FoodCategory.tatli));
      final deleted = state.todayEntries.single.id;
      await state.deleteEntry(deleted); // a soft-deleted row is wiped too
      state.draft.name = 'Taslak';

      await state.deleteAllData();

      for (final table in db.allTables) {
        expect(await db.select(table).get(), isEmpty,
            reason: table.actualTableName);
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);

      expect(state.setupComplete, isFalse);
      expect(state.user.name, '');
      expect(state.hasConsent, isFalse);
      expect(state.themeMode, ThemeMode.light);
      expect(state.favoriteRecipes, isEmpty);
      expect(state.todayEntries, isEmpty);
      expect(state.caloriesConsumedToday, 0);
      expect(state.waterGlasses, 0);
      expect(state.waterGoalMl, 2500);
      expect(state.weightHistory, isEmpty);
      expect(state.customFoods, isEmpty);
      expect(state.streakDays, 0);
      expect(state.draft.name, '');
      expect(state.hasDatabase, isTrue, reason: 'the app keeps working');

      // And a migration must not resurrect the old weight on next launch.
      final relaunched = await loaded(db: db);
      expect(relaunched.weightHistory, isEmpty);
    });

    test('works without a database too', () async {
      SharedPreferences.setMockInitialValues({'setup_complete': true});
      final state = await loaded();
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      await state.deleteAllData();
      expect(state.setupComplete, isFalse);
      expect(state.todayEntries, isEmpty);
    });

    test('load purges rows soft-deleted more than 30 days ago', () async {
      final db = memoryDb();
      now = DateTime(2026, 9, 1, 12);
      final old = await loaded(db: db, autoDispose: false);
      await old.addFoodToMeal(MealType.lunch, menemen, 1);
      await old.deleteEntry(old.todayEntries.single.id);
      old.dispose();
      expect(await db.select(db.foodLogEntries).get(), hasLength(1));

      now = DateTime(2026, 9, 20, 12);
      (await loaded(db: db, autoDispose: false)).dispose();
      expect(await db.select(db.foodLogEntries).get(), hasLength(1),
          reason: 'only 19 days old');

      now = DateTime(2026, 10, 7, 12);
      await loaded(db: db);
      expect(await db.select(db.foodLogEntries).get(), isEmpty);
    });
  });

  group('profile menus', () {
    Future<AppState> setUpUser({AppDatabase? db}) async {
      final state = await loaded(db: db);
      state.draft
        ..name = 'Ayşe Yılmaz'
        ..gender = Gender.female
        ..age = 27
        ..heightCm = 168
        ..weightKg = 70
        ..activityLevel = ActivityLevel.moderate
        ..goal = WeightGoal.lose
        ..weeklyPaceKg = 0.5;
      await state.completeSetup();
      return state;
    }

    test('setup now remembers gender, age, activity and goal type', () async {
      final state = await setUpUser();
      expect(state.user.calorieGoal, 1704, reason: 'same maths as before');
      final again = await loaded();
      expect(again.gender, Gender.female);
      expect(again.age, 27);
      expect(again.activityLevel, ActivityLevel.moderate);
      expect(again.weightGoal, WeightGoal.lose);
    });

    test('updatePersonalInfo persists and refreshes the initials', () async {
      await setUpUser();
      final state = await loaded();
      await state.updatePersonalInfo(
        name: '  Mehmet Can Demir ',
        email: 'mehmet@ornek.com',
        gender: Gender.male,
        age: 31,
        heightCm: 181.5,
        activityLevel: ActivityLevel.active,
      );
      expect(state.user.name, 'Mehmet Can Demir');
      expect(state.user.initials, 'MC');

      final again = await loaded();
      expect(again.user.name, 'Mehmet Can Demir');
      expect(again.user.email, 'mehmet@ornek.com');
      expect(again.user.heightCm, 181.5);
      expect(again.gender, Gender.male);
      expect(again.age, 31);
      expect(again.activityLevel, ActivityLevel.active);
      expect(again.user.calorieGoal, 1704,
          reason: 'goals only change from the goals screen');
    });

    test('suggestedTargets uses the stored profile, null when incomplete',
        () async {
      final state = await setUpUser();
      final t = state.suggestedTargets(
          goal: WeightGoal.maintain, weeklyPaceKg: 0.5)!;
      expect(t.calories, 2254);

      SharedPreferences.setMockInitialValues({
        'setup_complete': true,
        'user_weight': 70.0,
        'user_height': 168.0,
      });
      final legacy = await loaded();
      expect(legacy.gender, isNull);
      expect(
          legacy.suggestedTargets(goal: WeightGoal.lose, weeklyPaceKg: 0.5),
          isNull);
    });

    test('updateGoals persists goal type, weight, pace, kcal and macros',
        () async {
      await setUpUser();
      final state = await loaded();
      await state.updateGoals(
        goal: WeightGoal.gain,
        goalWeightKg: 74,
        weeklyPaceKg: 0.25,
        calorieGoal: 2500,
        proteinG: 140,
        carbsG: 300,
        fatG: 80,
      );
      final again = await loaded();
      expect(again.weightGoal, WeightGoal.gain);
      expect(again.user.goalWeightKg, 74);
      expect(again.weeklyPaceKg, 0.25);
      expect(again.user.calorieGoal, 2500);
      expect(
          (again.user.proteinGoalG, again.user.carbsGoalG, again.user.fatGoalG),
          (140, 300, 80));
    });

    test('effectiveGoal falls back to the weights when the type is unknown',
        () async {
      SharedPreferences.setMockInitialValues({
        'setup_complete': true,
        'user_weight': 80.0,
        'user_goal_weight': 72.0,
      });
      expect((await loaded()).effectiveGoal, WeightGoal.lose);
      SharedPreferences.setMockInitialValues({
        'setup_complete': true,
        'user_weight': 80.0,
        'user_goal_weight': 80.2,
      });
      expect((await loaded()).effectiveGoal, WeightGoal.maintain);
    });
  });

  group('notifications', () {
    test('enabling asks for permission, saves and schedules', () async {
      final fake = FakeReminderScheduler();
      final state = await loaded();
      state.reminders = fake;

      final granted = await state.updateNotificationSettings(
          const NotificationSettings(mealReminders: true));
      expect(granted, isTrue);
      expect(fake.permissionRequests, 1);
      expect(fake.applied.last.mealReminders, isTrue);

      final again = await loaded();
      expect(again.notificationSettings.mealReminders, isTrue);
    });

    test('a denied permission is reported but the choice is kept', () async {
      final fake = FakeReminderScheduler()..grant = false;
      final state = await loaded();
      state.reminders = fake;
      final granted = await state.updateNotificationSettings(
          const NotificationSettings(waterReminders: true));
      expect(granted, isFalse);
      expect(state.notificationSettings.waterReminders, isTrue);
    });

    test('turning everything off does not ask for permission', () async {
      final fake = FakeReminderScheduler();
      final state = await loaded();
      state.reminders = fake;
      await state.updateNotificationSettings(const NotificationSettings());
      expect(fake.permissionRequests, 0);
      expect(fake.applied.single.anyEnabled, isFalse);
    });

    test('saved reminders are re-scheduled on launch without a prompt',
        () async {
      SharedPreferences.setMockInitialValues({
        'notification_settings':
            const NotificationSettings(weeklySummary: true).toJson(),
      });
      final fake = FakeReminderScheduler();
      final state = AppState.forTesting()
        ..clock = (() => now)
        ..reminders = fake;
      addTearDown(state.dispose);
      await state.load();
      expect(fake.applied.single.weeklySummary, isTrue);
      expect(fake.permissionRequests, 0);
    });

    test('deleteAllData cancels every reminder', () async {
      final fake = FakeReminderScheduler();
      final state = await loaded();
      state.reminders = fake;
      await state.updateNotificationSettings(const NotificationSettings(
          mealReminders: true, waterReminders: true));
      await state.deleteAllData();
      expect(state.notificationSettings.anyEnabled, isFalse);
      expect(fake.applied.last.anyEnabled, isFalse);
    });
  });

  group('account', () {
    late FakeAuthService auth;

    Future<AppState> withAuth() async {
      auth = FakeAuthService();
      final state = AppState.forTesting()
        ..clock = (() => now)
        ..auth = auth;
      addTearDown(state.dispose);
      await state.load();
      return state;
    }

    test('without Supabase configured the app reports no account system',
        () async {
      final state = await loaded();
      expect(state.accountsAvailable, isFalse);
      expect(state.account, isNull);
    });

    test('sign up keeps name and e-mail for the setup wizard', () async {
      final state = await withAuth();
      final result = await state.signUp(
          name: ' Ayşe Yılmaz ', email: ' ayse@ornek.com ', password: 'sifre123');
      expect(result, SignUpResult.signedIn);
      expect(state.account?.email, 'ayse@ornek.com');
      expect(state.draft.name, 'Ayşe Yılmaz');
      expect(state.draft.email, 'ayse@ornek.com');
    });

    test('sign in prefills the wizard when this device has no profile',
        () async {
      final state = await withAuth();
      auth.addUser('can@ornek.com', 'sifre123', name: 'Can');
      await state.signIn(email: 'can@ornek.com', password: 'sifre123');
      expect(state.isSignedIn, isTrue);
      expect(state.draft.name, 'Can');
      expect(state.draft.email, 'can@ornek.com');
    });

    test('auth events refresh listeners; sign out clears the account',
        () async {
      final state = await withAuth();
      auth.addUser('can@ornek.com', 'sifre123');
      var notified = 0;
      state.addListener(() => notified++);
      await state.signIn(email: 'can@ornek.com', password: 'sifre123');
      await state.signOut();
      await pumpEventQueue();
      expect(state.isSignedIn, isFalse);
      expect(notified, greaterThanOrEqualTo(2));
    });

    test('a password-recovery link raises a one-shot flag', () async {
      final state = await withAuth();
      auth.emitPasswordRecovery();
      await pumpEventQueue();
      expect(state.takePendingPasswordRecovery(), isTrue);
      expect(state.takePendingPasswordRecovery(), isFalse);
    });

    test('failures surface as AuthFailure', () async {
      final state = await withAuth();
      await expectLater(
        state.signIn(email: 'kimse@ornek.com', password: 'sifre123'),
        throwsA(isA<AuthFailure>().having(
            (f) => f.code, 'code', AuthFailureCode.invalidCredentials)),
      );
    });

    test('signing out hides the account diary and signing back in restores it', () async {
      auth = FakeAuthService();
      final state = AppState.forTesting(openDatabase: (_) => AppDatabase.forTesting(NativeDatabase.memory()))
        ..clock = (() => now)
        ..auth = auth;
      addTearDown(state.dispose);
      await state.load();
      auth.addUser('can@ornek.com', 'sifre123');
      await state.signIn(email: 'can@ornek.com', password: 'sifre123');
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      await state.signOut();
      expect(state.todayEntries, isEmpty);
      await state.signIn(email: 'can@ornek.com', password: 'sifre123');
      expect(state.todayEntries, hasLength(1));
    });
  });

  group('profile sync (B3)', () {
    late FakeAuthService auth;
    late FakeSyncBackend cloud;

    Future<AppState> syncing({bool signIn = true, bool consent = true}) async {
      auth = FakeAuthService()..addUser('ayse@ornek.com', 'sifre123');
      final state = AppState.forTesting()
        ..clock = (() => now)
        ..auth = auth
        ..syncBackend = cloud;
      addTearDown(state.dispose);
      await state.load();
      if (signIn) {
        await state.signIn(email: 'ayse@ornek.com', password: 'sifre123');
      }
      if (consent) await state.giveCloudConsent();
      return state;
    }

    Future<void> completeSetup(AppState state) async {
      state.draft
        ..name = 'Ayşe'
        ..gender = Gender.female
        ..age = 27
        ..heightCm = 168
        ..weightKg = 70
        ..activityLevel = ActivityLevel.moderate
        ..goal = WeightGoal.lose
        ..weeklyPaceKg = 0.5;
      await state.completeSetup();
    }

    setUp(() => cloud = FakeSyncBackend());

    test('nothing is sent without the cloud consent', () async {
      final state = await syncing(consent: false);
      await completeSetup(state);
      await state.syncProfile();
      expect(cloud.fetches + cloud.pushes, 0);
      expect(state.hasCloudConsent, isFalse);
    });

    test('nothing is sent while signed out', () async {
      final state = await syncing(signIn: false);
      await completeSetup(state);
      await state.syncProfile();
      expect(cloud.fetches + cloud.pushes, 0);
    });

    test('a profile made on this device is pushed', () async {
      final state = await syncing();
      await completeSetup(state);
      await state.syncProfile();
      expect(cloud.profile?.calorieGoal, 1704);
      expect(cloud.profile?.gender, Gender.female);
      expect(cloud.profile?.weightKg, 70);
    });

    test('a fresh device pulls the profile, goals and health consent',
        () async {
      cloud.profile = ProfileSnapshot(
        createdAt: 1,
        updatedAt: 2,
        name: 'Ayşe',
        email: 'ayse@ornek.com',
        gender: Gender.female,
        age: 27,
        heightCm: 168,
        weightKg: 69.5,
        activityLevel: ActivityLevel.light,
        weightGoal: WeightGoal.lose,
        goalWeightKg: 64,
        weeklyPaceKg: 0.25,
        calorieGoal: 1650,
        proteinGoalG: 125,
        carbsGoalG: 170,
        fatGoalG: 50,
        allergies: const ['gluten'],
        allergyNote: '',
        consentVersion: kConsentVersion,
        consentAt: DateTime(2026, 9, 1).millisecondsSinceEpoch,
      );
      final state = await syncing();
      await state.syncProfile();

      expect(state.setupComplete, isTrue);
      expect(state.user.calorieGoal, 1650);
      expect(state.user.weightKg, 69.5);
      expect(state.activityLevel, ActivityLevel.light);
      expect(state.hasConsent, isTrue);
      expect(state.allergies.allergens.map((a) => a.name), ['gluten']);

      // ...and it survives a restart.
      final again = AppState.forTesting()..auth = auth;
      addTearDown(again.dispose);
      await again.load();
      expect(again.setupComplete, isTrue);
      expect(again.user.calorieGoal, 1650);
    });

    test('later edits are pushed; the newer side wins', () async {
      final state = await syncing();
      await completeSetup(state);
      await state.syncProfile();

      now = now.add(const Duration(minutes: 5));
      await state.updateGoals(
        goal: WeightGoal.lose,
        goalWeightKg: 63,
        weeklyPaceKg: 0.5,
        calorieGoal: 1600,
        proteinG: 120,
        carbsG: 170,
        fatG: 50,
      );
      await state.syncProfile();
      expect(cloud.profile?.calorieGoal, 1600);

      // Another device changed it later still.
      cloud.profile = cloud.profile!.copyWith(
          calorieGoal: 1550,
          updatedAt: cloud.profile!.updatedAt + 60000);
      await state.syncProfile();
      expect(state.user.calorieGoal, 1550);
    });

    test('a failing cloud never breaks the app', () async {
      final state = await syncing();
      await completeSetup(state);
      cloud.failWith = Exception('offline');
      await state.syncProfile(); // must not throw
      expect(state.user.calorieGoal, 1704);
    });

    test('revoking the cloud consent stops syncing', () async {
      final state = await syncing();
      await state.revokeCloudConsent();
      await completeSetup(state);
      await state.syncProfile();
      expect(cloud.pushes, 0);
      expect((await loaded()).hasCloudConsent, isFalse);
    });
  });

  group('push sync (B4)', () {
    late FakeAuthService auth;
    late FakeSyncBackend cloud;

    Future<AppState> start({bool consent = true}) async {
      auth = FakeAuthService()..addUser('ayse@ornek.com', 'sifre123');
      cloud = FakeSyncBackend();
      final state = AppState.forTesting(openDatabase: (_) => AppDatabase.forTesting(NativeDatabase.memory()))
        ..clock = (() => now)
        ..auth = auth
        ..syncBackend = cloud
        ..syncDelay = const Duration(milliseconds: 1);
      addTearDown(state.dispose);
      await state.load();
      await state.signIn(email: 'ayse@ornek.com', password: 'sifre123');
      if (consent) await state.giveCloudConsent();
      return state;
    }

    test('a logged food reaches the cloud and the status says so', () async {
      final state = await start();
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      await state.syncNow();
      expect(cloud.table('food_log_entries').values.single['food_name'],
          'Menemen');
      expect(state.syncStatus, SyncStatus.upToDate);
      expect(state.lastSyncedAt, now);
    });

    test('writes are sent automatically after a short delay', () async {
      final state = await start();
      await state.setWaterGlasses(4);
      await state.logWeight(70.2);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await state.syncNow(); // waits for any run in progress
      expect(cloud.table('water_logs').values.single['glasses'], 4);
      expect(cloud.table('weight_entries').values.single['kg'], 70.2);
    });

    test('data logged in the account before consent is uploaded once consent is given',
        () async {
      final state = await start(consent: false);
      await state.addFoodToMeal(MealType.dinner, menemen, 2);
      expect(cloud.tables, isEmpty);
      await state.giveCloudConsent();
      expect(cloud.table('food_log_entries'), hasLength(1));
    });

    test('without consent nothing is sent and the status is off', () async {
      final state = await start(consent: false);
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      await state.syncNow();
      expect(cloud.tables, isEmpty);
      expect(state.syncStatus, SyncStatus.off);
    });

    test('a failure is reported and the next attempt catches up', () async {
      final state = await start();
      cloud.failWith = Exception('offline');
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      await state.syncNow();
      expect(state.syncStatus, SyncStatus.error);

      cloud.failWith = null;
      await state.syncNow();
      expect(state.syncStatus, SyncStatus.upToDate);
      expect(cloud.table('food_log_entries'), hasLength(1));
    });

    test('a record the server rejects is not reported as up to date', () async {
      final state = await start();
      final bad = await state.addFoodToMeal(MealType.lunch, menemen, 1);
      cloud.rejectIds.add(bad.id);
      await state.logWeight(70.2);
      await state.syncNow();
      expect(state.syncStatus, SyncStatus.error);
      expect(cloud.table('weight_entries'), hasLength(1)); // the rest went out

      cloud.rejectIds.clear();
      await state.syncNow();
      expect(state.syncStatus, SyncStatus.upToDate);
      expect(cloud.table('food_log_entries'), hasLength(1));
    });

    test('signing out turns the status off', () async {
      final state = await start();
      await state.syncNow();
      await state.signOut();
      expect(state.syncStatus, SyncStatus.off);
    });
  });

  group('pull sync (B5)', () {
    late FakeSyncBackend cloud;
    late int at;

    setUp(() {
      cloud = FakeSyncBackend();
      at = now.toUtc().millisecondsSinceEpoch;
    });

    // A phone with its own database, signed in to the shared account.
    Future<AppState> phone(
        {bool consent = true, QueryInterceptor? interceptor}) async {
      SharedPreferences.setMockInitialValues({});
      final state = AppState.forTesting(
          openDatabase: (_) => AppDatabase.forTesting(
              interceptor == null
                  ? NativeDatabase.memory()
                  : NativeDatabase.memory().interceptWith(interceptor)))
        ..clock = (() => now)
        ..auth = (FakeAuthService()..addUser('ayse@ornek.com', 'sifre123'))
        ..syncBackend = cloud;
      addTearDown(state.dispose);
      await state.load();
      await state.signIn(email: 'ayse@ornek.com', password: 'sifre123');
      if (consent) await state.giveCloudConsent();
      return state;
    }

    Map<String, Object?> weight(String id, double kg, int measuredAt) => {
          'id': id, 'created_at': at, 'updated_at': at, 'deleted_at': null,
          'date': dateKey(now), 'kg': kg, 'measured_at': measuredAt,
        };
    Map<String, Object?> water(int glasses, int updatedAt) => {
          'id': 'w1', 'created_at': at, 'updated_at': updatedAt,
          'deleted_at': null, 'date': dateKey(now), 'glasses': glasses,
        };

    test('a new phone shows everything the first one saved', () async {
      final first = await phone();
      await first.completeSetup();
      await first.addFoodToMeal(MealType.lunch, menemen, 1);
      await first.setWaterGlasses(4);
      await first.logWeight(68.4);
      await first.addCustomFood(const CustomFood(
          id: '', name: 'Ev ekmeği', servingLabel: '1 dilim',
          kcalPerServing: 80, proteinG: 3, carbsG: 16, fatG: 0,
          category: FoodCategory.hamurIsi, barcode: '869'));
      await first.syncNow();

      final second = await phone();
      expect(second.syncStatus, SyncStatus.upToDate);
      expect(second.setupComplete, isTrue);
      expect(second.todayEntries.single.foodName, 'Menemen');
      expect(second.caloriesConsumedToday, first.caloriesConsumedToday);
      expect(second.streakDays, 1);
      expect(second.waterGlasses, 4);
      expect(second.weightHistory, hasLength(first.weightHistory.length));
      expect(second.user.weightKg, 68.4);
      expect(second.customFoodForBarcode('869')?.name, 'Ev ekmeği');

      // ...and a deletion there disappears here.
      await second.deleteEntry(second.todayEntries.single.id);
      await second.syncNow();
      await first.syncNow();
      expect(first.todayEntries, isEmpty);
      expect(first.streakDays, 0);
    });

    test('without cloud consent nothing is fetched', () async {
      cloud.seed('water_logs', water(5, at));
      final state = await phone(consent: false);
      await state.syncNow();
      expect(cloud.reads, isEmpty);
      expect(state.waterGlasses, 0);
    });

    test('the profile weight follows the latest measurement', () async {
      final state = await phone();
      await state.completeSetup();
      cloud
        ..seed('weight_entries', weight('old', 90, at - 1000))
        ..seed('weight_entries', weight('new', 66.6, at + 1000));
      await state.syncNow();
      expect(state.user.weightKg, 66.6);
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getKeys().singleWhere((k) => k.endsWith('user_weight'));
      expect(prefs.getDouble(key), 66.6);
      await state.syncNow();
      expect(state.user.weightKg, 66.6);
    });

    test('water tapped during a pull stays on screen', () async {
      final state = await phone();
      cloud
        ..seed('water_logs', water(5, at - 1000))
        ..onFetchRows = (table) async {
          if (table == 'water_logs') await state.setWaterGlasses(2);
        };
      await state.syncNow();
      expect(state.waterGlasses, 2);
      cloud.onFetchRows = null;
      await state.syncNow();
      expect(state.waterGlasses, 2);
      expect(cloud.table('water_logs').values.single['glasses'], 2);
    });

    test('water tapped while the pulled value is being read stays', () async {
      final reads = _SlowWaterRead();
      final state = await phone(interceptor: reads);
      cloud.seed('water_logs', water(5, at - 1000));
      Future<void>? tap;
      reads.duringRead = () => tap ??= state.setWaterGlasses(3);
      await state.syncNow();
      expect(tap, isNotNull);
      await tap;
      expect(state.waterGlasses, 3);
    });

    test('rows stored before a dropped connection are shown', () async {
      final state = await phone();
      cloud
        ..seed('weight_entries', weight('k', 71, at))
        ..onFetchRows = (table) async {
          if (table == 'water_logs') throw Exception('offline');
        };
      await state.syncNow();
      expect(state.syncStatus, SyncStatus.error);
      expect(state.weightHistory.single.kg, 71);
    });
  });

  test('deleteAllData waits for a running sync, so it cannot bring data back',
      () async {
    final auth = FakeAuthService()..addUser('ayse@ornek.com', 'sifre123');
    final cloud = FakeSyncBackend();
    final state = AppState.forTesting()
      ..clock = (() => now)
      ..auth = auth
      ..syncBackend = cloud;
    addTearDown(state.dispose);
    await state.load(db: memoryDb());
    await state.signIn(email: 'ayse@ornek.com', password: 'sifre123');
    await state.giveCloudConsent();

    // A sync is in flight (slow network) when the user wipes everything;
    // the cloud still has a profile that would be pulled in.
    cloud
      ..profile = const ProfileSnapshot(
          createdAt: 1, updatedAt: 2, name: 'Eski', calorieGoal: 1800)
      ..gate = Completer<void>();
    final running = state.syncNow();
    final wipe = state.deleteAllData();
    cloud.gate!.complete();
    await running;
    await wipe;

    expect(state.setupComplete, isFalse);
    expect(state.user.name, '');
    expect((await loaded()).setupComplete, isFalse);
  });
}

/// Holds back the answer of "glasses of this day" so something else can
/// happen between the read and its use.
class _SlowWaterRead extends QueryInterceptor {
  void Function()? duringRead;

  @override
  Future<List<Map<String, Object?>>> runSelect(
      QueryExecutor executor, String statement, List<Object?> args) async {
    final rows = await super.runSelect(executor, statement, args);
    if (duringRead != null &&
        statement.startsWith('SELECT * FROM "water_logs"')) {
      duringRead!();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    return rows;
  }
}
