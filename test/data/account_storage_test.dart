import 'dart:async';

import 'package:denge/data/app_state.dart';
import 'package:denge/data/auth.dart';
import 'package:denge/data/barcode_history.dart';
import 'package:denge/data/custom_food.dart';
import 'package:denge/data/db/app_database.dart';
import 'package:denge/data/health_consent.dart';
import 'package:denge/data/models.dart';
import 'package:denge/data/repositories/food_log_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_auth_service.dart';
import '../helpers/fake_sync_backend.dart';
import 'food_log_entry_test.dart' show menemen;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const alice = 'alice@example.test';
  const bob = 'bob@example.test';
  const password = 'testing123';
  final date = DateTime(2026, 11, 3, 12);

  late FakeAuthService auth;
  late Map<String, AppDatabase> databases;
  late AppDatabase legacy;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    auth = FakeAuthService()
      ..addUser(alice, password, name: 'Alice')
      ..addUser(bob, password, name: 'Bob');
    databases = {};
    legacy = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(legacy.close);
    addTearDown(() async {
      for (final db in databases.values) {
        await db.close();
      }
    });
  });

  Future<AppState> start({FakeSyncBackend? backend}) async {
    final state =
        AppState.forTesting(
            openDatabase: (scope) => databases.putIfAbsent(
              scope,
              () => AppDatabase.forTesting(NativeDatabase.memory()),
            ),
            closeDatabasesOnDispose: false,
          )
          ..clock = (() => date)
          ..auth = auth
          ..syncBackend = backend;
    addTearDown(state.dispose);
    await state.load(db: legacy);
    return state;
  }

  test('guest and two accounts keep separate records and consent', () async {
    final aliceCloud = FakeSyncBackend();
    final state = await start(backend: aliceCloud);
    final guest = await state.addFoodToMeal(MealType.breakfast, menemen, 3);
    state.setThemeMode(ThemeMode.dark);

    await state.signIn(email: alice, password: password);
    expect(state.todayEntries, isEmpty);
    await state.giveCloudConsent();
    aliceCloud.failWith = Exception('offline');
    await state.completeSetup();
    await state.saveHealthConsent(allergies: AllergyProfile.none, now: date);
    final first = await state.addFoodToMeal(MealType.lunch, menemen, 1);
    await state.setWaterGlasses(4);
    await state.setWaterGoalMl(3000);
    await state.logWeight(67.5);
    state.toggleFavoriteRecipeTitle('Menemen');
    await state.addCustomFood(
      const CustomFood(
        id: '',
        name: 'Ev ekmeği',
        servingLabel: '1 dilim',
        kcalPerServing: 80,
        proteinG: 3,
        carbsG: 16,
        fatG: 0,
        category: FoodCategory.hamurIsi,
      ),
    );
    await state.syncNow();
    expect(aliceCloud.table('food_log_entries'), isEmpty);

    await state.signOut();
    expect(state.todayEntries.single.id, guest.id);
    expect(state.hasCloudConsent, isFalse);
    expect(state.hasConsent, isFalse);

    final bobCloud = FakeSyncBackend();
    state.syncBackend = bobCloud;
    await state.signIn(email: bob, password: password);
    expect(state.todayEntries, isEmpty);
    expect(state.waterGlasses, 0);
    expect(state.waterGoalMl, AppState.defaultWaterGoalMl);
    expect(state.weightHistory, isEmpty);
    expect(state.favoriteRecipes, isEmpty);
    expect(state.customFoods, isEmpty);
    expect(state.setupComplete, isFalse);
    expect(state.hasConsent, isFalse);
    expect(state.hasCloudConsent, isFalse);
    expect(state.lastSyncedAt, isNull);
    expect(state.themeMode, ThemeMode.dark);
    expect(bobCloud.batches, isEmpty);

    await state.giveCloudConsent();
    final second = await state.addFoodToMeal(MealType.dinner, menemen, 2);
    await state.syncNow();
    expect(bobCloud.table('food_log_entries').keys, [second.id]);
    expect(bobCloud.table('water_logs'), isEmpty);
    expect(bobCloud.table('weight_entries'), isEmpty);
    expect(bobCloud.table('custom_foods'), isEmpty);

    await state.deleteAllData();
    await state.signOut();
    expect(state.todayEntries.single.id, guest.id);
    state.syncBackend = aliceCloud;
    aliceCloud.failWith = null;
    await state.signIn(email: alice, password: password);
    expect(state.hasCloudConsent, isTrue);
    expect(state.hasConsent, isTrue);
    expect(state.todayEntries.single.id, first.id);
    expect(state.waterGlasses, 4);
    expect(state.waterGoalMl, 3000);
    expect(state.weightHistory.last.kg, 67.5);
    expect(state.favoriteRecipes, contains('Menemen'));
    expect(state.customFoods.single.name, 'Ev ekmeği');
    expect(aliceCloud.table('food_log_entries').keys, [first.id]);

    final reopened = await start(backend: aliceCloud);
    await reopened.syncNow();
    expect(reopened.account?.email, alice);
    expect(reopened.todayEntries.single.id, first.id);
    expect(reopened.hasCloudConsent, isTrue);
  });

  test(
    'legacy rows stay with the matching account and require fresh cloud consent',
    () async {
      SharedPreferences.setMockInitialValues({
        'user_email': alice.toUpperCase(),
        'setup_complete': true,
        'user_name': 'Alice',
        'user_weight': 71.0,
        'cloud_consent_version': AppState.kCloudConsentVersion,
      });
      final oldEntry = FoodLogEntry.fromFood(menemen, 1, MealType.dinner, date);
      final saved = await FoodLogRepository(legacy).add(oldEntry, date);
      final cloud = FakeSyncBackend();
      final state = await start(backend: cloud);
      expect(state.todayEntries, isEmpty);
      await state.signIn(email: bob, password: password);
      expect(state.todayEntries, isEmpty);
      expect(state.setupComplete, isFalse);
      await state.giveCloudConsent();
      expect(cloud.table('food_log_entries'), isEmpty);

      await state.signOut();
      await state.signIn(email: alice, password: password);
      expect(state.todayEntries.single.id, saved.id);
      expect(state.user.name, 'Alice');
      expect(state.hasCloudConsent, isFalse);
      await state.signOut();
      expect(state.todayEntries, isEmpty);
      expect(
        (await FoodLogRepository(legacy).entriesForDate(saved.date)).single.id,
        saved.id,
      );
    },
  );

  test('legacy data without an identifiable owner stays on disk', () async {
    SharedPreferences.setMockInitialValues({
      'cloud_consent_version': AppState.kCloudConsentVersion,
    });
    final repo = FoodLogRepository(legacy);
    final saved = await repo.add(
      FoodLogEntry.fromFood(menemen, 1, MealType.dinner, date),
      date,
    );
    final cloud = FakeSyncBackend();
    final state = await start(backend: cloud);
    expect(state.todayEntries, isEmpty);
    await state.signIn(email: alice, password: password);
    expect(state.todayEntries, isEmpty);
    expect(state.hasCloudConsent, isFalse);
    await state.giveCloudConsent();
    expect(cloud.table('food_log_entries'), isEmpty);
    expect((await repo.entriesForDate(saved.date)).single.id, saved.id);
  });

  test(
    'an externally changed session stops a running push before sending rows',
    () async {
      final cloud = FakeSyncBackend();
      final state = await start(backend: cloud);
      await state.signIn(email: alice, password: password);
      await state.giveCloudConsent();
      await state.addFoodToMeal(MealType.lunch, menemen, 1);

      final gate = Completer<void>();
      cloud.gate = gate;
      final syncing = state.syncNow();
      await auth.signIn(email: bob, password: password);
      final changed = Completer<void>();
      state.addListener(() {
        if (state.externalSessionRevision > 0 && !changed.isCompleted) {
          changed.complete();
        }
      });
      gate.complete();
      await syncing;
      await changed.future.timeout(const Duration(seconds: 5));

      expect(state.account?.email, bob);
      expect(state.todayEntries, isEmpty);
      expect(state.hasCloudConsent, isFalse);
      expect(cloud.table('food_log_entries'), isEmpty);
    },
  );

  group('leaving an account (B6)', () {
    late FakeSyncBackend cloud;
    setUp(() => cloud = FakeSyncBackend());

    Future<AppState> signedIn({bool consent = true}) async {
      final state = await start(backend: cloud);
      await state.addFoodToMeal(MealType.breakfast, menemen, 3); // guest
      state.setThemeMode(ThemeMode.dark);
      await state.signIn(email: alice, password: password);
      if (consent) await state.giveCloudConsent();
      return state;
    }

    Future<int> rows(AppDatabase db) async => [
      for (final t in db.userTables) (await db.select(t).get()).length,
    ].fold<int>(0, (a, b) => a + b);

    test('unsent records go out before signing out', () async {
      final state = await signedIn();
      final entry = await state.addFoodToMeal(MealType.lunch, menemen, 1);
      expect(cloud.table('food_log_entries'), isEmpty);
      expect(await state.sendBeforeSignOut(), isTrue);
      expect(cloud.table('food_log_entries').keys, [entry.id]);
    });

    test('offline it warns; the records stay and go out next time', () async {
      final state = await signedIn();
      cloud.failWith = Exception('offline');
      final entry = await state.addFoodToMeal(MealType.lunch, menemen, 1);
      expect(await state.sendBeforeSignOut(), isFalse);

      await state.signOut();
      expect(state.todayEntries.single.id, isNot(entry.id));
      cloud.failWith = null;
      await state.signIn(email: alice, password: password);
      expect(state.todayEntries.single.id, entry.id);
      expect(cloud.table('food_log_entries').keys, [entry.id]);
    });

    test('a record the server refuses or a silent server also warns', () async {
      final state = await signedIn();
      final entry = await state.addFoodToMeal(MealType.lunch, menemen, 1);
      cloud.rejectIds.add(entry.id);
      expect(await state.sendBeforeSignOut(), isFalse);

      cloud.rejectIds.clear();
      cloud.gate = Completer<void>();
      expect(
        await state.sendBeforeSignOut(limit: const Duration(milliseconds: 20)),
        isFalse,
      );
      cloud.gate!.complete();
      expect(await state.sendBeforeSignOut(), isTrue);
    });

    test('without cloud backup there is nothing to send or warn about',
        () async {
      final state = await signedIn(consent: false);
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      expect(await state.sendBeforeSignOut(), isTrue);
      expect(cloud.tables, isEmpty);
    });

    test('deleting the account clears cloud, phone and session only for it',
        () async {
      final state = await signedIn();
      await state.completeSetup();
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      await state.setWaterGlasses(4);
      await state.setWaterGoalMl(3000);
      state.toggleFavoriteRecipeTitle('Menemen');
      await state.toggleFavoriteFood(const RecentProduct('869', menemen));
      await state.syncNow();
      final aliceDb = databases.values.last;
      expect(await rows(aliceDb), greaterThan(0));
      final prefs = await SharedPreferences.getInstance();
      Iterable<String> hers() => prefs.getKeys().where(
        (k) => k.startsWith('scope:account_') || k.contains('u-$alice'),
      );
      expect(hers(), contains('favorite_foods_v1_u-$alice'));

      await state.deleteAccount();
      expect(cloud.deletedAccounts, ['u-$alice']);
      expect(cloud.profile, isNull);
      expect(state.isSignedIn, isFalse);
      expect(auth.currentUser, isNull);
      expect(await rows(aliceDb), 0);
      expect(hers(), isEmpty);
      // The offline profile and the display settings are not hers.
      expect(state.todayEntries.single.amount, 3);
      expect(state.themeMode, ThemeMode.dark);

      await state.syncNow();
      expect(cloud.tables.values.every((t) => t.isEmpty), isTrue);
    });

    test('if the server does not confirm, nothing here is lost', () async {
      final state = await signedIn();
      final entry = await state.addFoodToMeal(MealType.lunch, menemen, 1);
      cloud.failWith = Exception('offline');
      await expectLater(
        state.deleteAccount(),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthFailureCode.network,
          ),
        ),
      );
      expect(state.account?.email, alice);
      expect(state.hasCloudConsent, isTrue);
      expect(state.todayEntries.single.id, entry.id);

      cloud.failWith = null;
      await state.syncNow();
      expect(cloud.table('food_log_entries').keys, [entry.id]);
    });

    test('a failed clean-up keeps the session so it can be repeated', () async {
      final state = await signedIn();
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      final db = databases.values.last;
      await db.customStatement(
        'CREATE TRIGGER keep BEFORE DELETE ON food_log_entries '
        "BEGIN SELECT RAISE(ABORT, 'disk'); END",
      );
      await expectLater(
        state.deleteAccount(),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.code,
            'code',
            AuthFailureCode.localCleanup,
          ),
        ),
      );
      expect(state.account?.email, alice);

      await db.customStatement('DROP TRIGGER keep');
      await state.deleteAccount();
      expect(await rows(db), 0);
      expect(state.isSignedIn, isFalse);
    });

    test('an account whose backup was switched off can be deleted', () async {
      final state = await signedIn();
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      await state.syncNow();
      await state.revokeCloudConsent();
      await state.deleteAccount();
      expect(cloud.deletedAccounts, hasLength(1));
      expect(cloud.table('food_log_entries'), isEmpty);
    });

    test('a running sync ends first and sends nothing afterwards', () async {
      final state = await signedIn();
      await state.addFoodToMeal(MealType.lunch, menemen, 1);
      final gate = cloud.gate = Completer<void>();
      final syncing = state.syncNow();
      final deleting = state.deleteAccount();
      await pumpEventQueue();
      expect(cloud.deletedAccounts, isEmpty);
      gate.complete();
      await syncing;
      await deleting;
      expect(cloud.batches, isEmpty);
      expect(cloud.tables.values.every((t) => t.isEmpty), isTrue);
    });
  });

  test('rows still on their way never reach the next account', () async {
    final cloud = FakeSyncBackend();
    final state = await start(backend: cloud);
    await state.signIn(email: alice, password: password);
    await state.giveCloudConsent();
    final aliceDb = databases.values.last;
    cloud.seed('weight_entries', {
      'id': 'k1',
      'created_at': 1,
      'updated_at': 1,
      'deleted_at': null,
      'date': '2026-11-03',
      'kg': 67.5,
      'measured_at': 1,
    });

    final asked = Completer<void>();
    final gate = Completer<void>();
    cloud.onFetchRows = (table) async {
      if (table != 'weight_entries') return;
      asked.complete();
      await gate.future;
    };
    final syncing = state.syncNow();
    await asked.future;
    await auth.signIn(email: bob, password: password);
    final changed = Completer<void>();
    state.addListener(() {
      if (state.externalSessionRevision > 0 && !changed.isCompleted) {
        changed.complete();
      }
    });
    gate.complete();
    await syncing;
    await changed.future.timeout(const Duration(seconds: 5));

    expect(state.account?.email, bob);
    expect(state.weightHistory, isEmpty);
    for (final db in {legacy, aliceDb, ...databases.values}) {
      expect(await db.select(db.weightEntries).get(), isEmpty);
    }
  });
}
