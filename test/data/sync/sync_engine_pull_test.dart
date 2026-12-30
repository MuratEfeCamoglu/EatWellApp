import 'package:denge/data/db/app_database.dart';
import 'package:denge/data/models.dart';
import 'package:denge/data/repositories/food_log_repository.dart';
import 'package:denge/data/repositories/water_repository.dart';
import 'package:denge/data/repositories/weight_repository.dart';
import 'package:denge/data/sync/sync_engine.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_sync_backend.dart';
import '../food_log_entry_test.dart' show menemen;

void main() {
  late AppDatabase db;
  late FakeSyncBackend cloud;
  late SyncEngine engine;
  final now = DateTime(2026, 10, 8, 12);
  int ms(DateTime t) => t.toUtc().millisecondsSinceEpoch;

  AppDatabase memory() {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    return db;
  }

  setUp(() {
    db = memory();
    cloud = FakeSyncBackend();
    engine = SyncEngine(db, cloud);
  });

  Map<String, Object?> food(String id,
          {int updatedAt = 10, int? deletedAt, String name = 'Menemen'}) =>
      {
        'id': id,
        'created_at': 1,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'date': '2026-10-08',
        'meal': 'lunch',
        'food_name': name,
        'brand': '',
        'serving_label': '1 porsiyon',
        'amount': 1, // JSON sends whole doubles as ints
        'kcal': 120,
        'protein_g': 6,
        'carbs_g': 5.5,
        'fat_g': 8,
        'source': 'catalog',
        'source_ref': null,
        'logged_at': 1,
      };
  Map<String, Object?> water(String id, int glasses, {int updatedAt = 10}) => {
        'id': id,
        'created_at': 1,
        'updated_at': updatedAt,
        'deleted_at': null,
        'date': '2026-10-08',
        'glasses': glasses,
      };

  Future<Map<String, FoodLogRow>> foods([AppDatabase? of]) async => {
        for (final r in await (of ?? db).select((of ?? db).foodLogEntries).get())
          r.id: r,
      };
  Future<FoodLogEntry> addFood(AppDatabase to, DateTime at) =>
      FoodLogRepository(to)
          .add(FoodLogEntry.fromFood(menemen, 1, MealType.lunch, at), at);

  group('merging', () {
    test('new rows of all four tables arrive and are not sent back', () async {
      cloud
        ..seed('food_log_entries', food('f1'))
        ..seed('water_logs', water('w1', 5))
        ..seed('weight_entries', {
          'id': 'k1', 'created_at': 1, 'updated_at': 10, 'deleted_at': null,
          'date': '2026-10-08', 'kg': 70, 'measured_at': 5,
        })
        ..seed('custom_foods', {
          'id': 'c1', 'created_at': 1, 'updated_at': 10, 'deleted_at': null,
          'name': 'Börek', 'brand': '', 'serving_label': '1 dilim',
          'kcal_per_serving': 310, 'protein_g': 9, 'carbs_g': 30, 'fat_g': 17,
          'category': 'hamurIsi', 'barcode': '869',
        });

      expect(await engine.pull(), 4);
      final f = (await foods())['f1']!;
      expect(f.foodName, 'Menemen');
      expect(f.amount, 1.0);
      expect(f.carbsG, 5.5);
      expect(f.syncedAt, f.updatedAt);
      expect(f.serverUpdatedAt, isNotNull);
      expect((await db.select(db.waterLogs).get()).single.glasses, 5);
      expect((await db.select(db.weightEntries).get()).single.kg, 70.0);
      expect((await db.select(db.customFoods).get()).single.barcode, '869');
      expect((await engine.push()).pushed, 0);
    });

    test('an older cloud row never overwrites a newer local one', () async {
      cloud.seed('food_log_entries', food('f1', updatedAt: 10));
      await engine.pull();
      await db.foodLogDao.updateMeal('f1', 'dinner', now);

      await engine.pull();
      final row = (await foods())['f1']!;
      expect(row.meal, 'dinner');
      expect(row.syncedAt, lessThan(row.updatedAt), reason: 'still to be sent');
      await engine.push();
      expect(cloud.table('food_log_entries')['f1']!['meal'], 'dinner');
    });

    test('a newer cloud row replaces the local one', () async {
      cloud.seed('food_log_entries', food('f1', updatedAt: 10));
      await engine.pull();
      cloud.seed('food_log_entries', food('f1', updatedAt: 20, name: 'Çorba'));
      expect(await engine.pull(), 1);
      expect((await foods())['f1']!.foodName, 'Çorba');
    });

    test('a deletion arrives, and undoing it does too', () async {
      cloud.seed('food_log_entries', food('f1', updatedAt: 10));
      await engine.pull();
      cloud.seed('food_log_entries', food('f1', updatedAt: 20, deletedAt: 20));
      await engine.pull();
      expect((await foods())['f1']!.deletedAt, 20);
      expect(await db.foodLogDao.entriesForDate('2026-10-08'), isEmpty);

      cloud.seed('food_log_entries', food('f1', updatedAt: 30));
      await engine.pull();
      expect((await foods())['f1']!.deletedAt, isNull);
    });

    test('a deletion of a row this phone never had is skipped', () async {
      cloud.seed('food_log_entries', food('gone', deletedAt: 10));
      expect(await engine.pull(), 0);
      expect(await foods(), isEmpty);
    });

    test('pulling again changes nothing and wakes no stream', () async {
      cloud
        ..seed('food_log_entries', food('f1'))
        ..seed('water_logs', water('w1', 5));
      await engine.pull();
      var updates = 0;
      final sub = db
          .tableUpdates(TableUpdateQuery.onAllTables(db.userTables))
          .listen((_) => updates++);
      addTearDown(sub.cancel);
      expect(await engine.pull(), 0);
      await pumpEventQueue();
      expect(updates, 0);
    });

    test('a push the server ignored still ends with the newer cloud row',
        () async {
      final mine = await addFood(db, now);
      cloud.seed('food_log_entries',
          food(mine.id, updatedAt: ms(now) + 1000, name: 'Çorba'));
      await engine.push();
      await engine.pull();
      final row = (await foods())[mine.id]!;
      expect(row.foodName, 'Çorba');
      expect(row.syncedAt, row.updatedAt);
    });

    test('an edit made while a page is on its way is kept', () async {
      cloud.seed('food_log_entries', food('f1', updatedAt: 10));
      await engine.pull();
      cloud
        ..seed('food_log_entries', food('f1', updatedAt: 20, name: 'Çorba'))
        ..onFetchRows = (table) async {
          if (table == 'food_log_entries') {
            await db.foodLogDao.updateMeal('f1', 'snack', now);
          }
        };
      await engine.pull();
      expect((await foods())['f1']!.meal, 'snack');
      expect((await engine.push()).pushed, 1);
    });

    test('an edit wins even if this phone\'s clock is behind', () async {
      final ahead = ms(now.add(const Duration(hours: 1)));
      cloud
        ..seed('food_log_entries', food('f1', updatedAt: ahead))
        ..seed('water_logs', water('w1', 5, updatedAt: ahead));
      await engine.pull();

      await db.foodLogDao.updateMeal('f1', 'dinner', now);
      await WaterRepository(db).setGlasses('2026-10-08', 6, now);
      expect((await engine.push()).pushed, 2);
      await engine.pull();
      expect((await foods())['f1']!.meal, 'dinner');
      expect(cloud.table('food_log_entries')['f1']!['meal'], 'dinner');
      expect(cloud.table('water_logs')['w1']!['glasses'], 6);
    });
  });

  group('water', () {
    test('a newer day from another phone is adopted with its id', () async {
      await WaterRepository(db).setGlasses('2026-10-08', 2, now);
      cloud.seed('water_logs', water('theirs', 7, updatedAt: ms(now) + 1));
      await engine.pull();
      final row = (await db.select(db.waterLogs).get()).single;
      expect((row.id, row.glasses), ('theirs', 7));
    });

    test('an older one leaves this phone\'s glasses alone', () async {
      await WaterRepository(db).setGlasses('2026-10-08', 2, now);
      cloud.seed('water_logs', water('theirs', 7, updatedAt: 1));
      expect(await engine.pull(), 0);
      expect((await db.select(db.waterLogs).get()).single.glasses, 2);
    });
  });

  group('pages', () {
    setUp(() => engine = SyncEngine(db, cloud, pageSize: 2));
    Iterable<int> pages() => cloud.reads
        .where((r) => r.table == 'food_log_entries')
        .map((r) => r.rows);

    test('rows with the same server time are not lost between pages', () async {
      for (final id in ['a', 'b', 'c', 'd', 'e']) {
        cloud.seed('food_log_entries', food(id), serverTime: 100000);
      }
      expect(await engine.pull(), 5);
      expect(pages(), [2, 2, 1]);
    });

    test('an interrupted pull keeps its pages and continues there', () async {
      const step = 60000; // beyond SyncEngine.pullOverlap
      for (var i = 1; i <= 5; i++) {
        cloud.seed('food_log_entries', food('f$i'), serverTime: i * step);
      }
      var calls = 0;
      cloud.onFetchRows = (table) async {
        if (table == 'food_log_entries' && ++calls == 2) {
          throw Exception('offline');
        }
      };
      await expectLater(engine.pull(), throwsException);
      expect((await foods()).keys, {'f1', 'f2'});
      expect(await db.syncDao.pulledUntil(db.foodLogEntries), 2 * step);

      cloud
        ..onFetchRows = null
        ..reads.clear();
      expect(await engine.pull(), 3);
      expect((await foods()).keys, {'f1', 'f2', 'f3', 'f4', 'f5'});
      final first = cloud.reads.firstWhere((r) => r.table == 'food_log_entries');
      expect(first.since, 2 * step - SyncEngine.pullOverlap.inMilliseconds);
    });

    test('a row that became visible late is still found', () async {
      cloud.seed('food_log_entries', food('later'), serverTime: 100000);
      await engine.pull();
      cloud.seed('food_log_entries', food('late'), serverTime: 99000);
      expect(await engine.pull(), 1);
      expect((await foods()).keys, {'later', 'late'});
      expect(await db.syncDao.pulledUntil(db.foodLogEntries), 100000,
          reason: 'the cursor never moves back');
    });

    test('a page whose rows cannot be stored does not move the cursor',
        () async {
      cloud
        ..seed('food_log_entries', food('ok'), serverTime: 100000)
        ..seed('food_log_entries', food('bad')..['kcal'] = null,
            serverTime: 100001);
      await expectLater(engine.pull(), throwsA(anything));
      expect(await foods(), isEmpty);
      expect(await db.syncDao.pulledUntil(db.foodLogEntries), 0);
    });

    test('nothing is stored once syncing is no longer allowed', () async {
      var allowed = true;
      final guarded = SyncEngine(db, cloud, canSync: () => allowed);
      cloud
        ..seed('food_log_entries', food('f1'))
        ..onFetchRows = (table) async => allowed = false;
      expect(await guarded.pull(), 0);
      expect(await foods(), isEmpty);
      expect(cloud.reads, hasLength(1));
    });
  });

  test('two phones end up with the same diary, water and weight', () async {
    final other = memory();
    final otherEngine = SyncEngine(other, cloud);
    Future<void> sync(SyncEngine e) async {
      await e.push();
      await e.pull();
    }

    final first = await addFood(db, now);
    final second = await addFood(db, now.add(const Duration(seconds: 1)));
    await WaterRepository(db).setGlasses('2026-10-08', 3, now);
    await WeightRepository(db).addEntry(70.5, now);
    await sync(engine);
    // The other phone counted water on the same day, later.
    final later = now.add(const Duration(minutes: 5));
    await WaterRepository(other).setGlasses('2026-10-08', 4, later);
    await sync(otherEngine);
    expect((await foods(other)).keys, {first.id, second.id});

    // Edit one entry and delete the other on the second phone.
    await other.foodLogDao.updateAmount(first.id, 2, later);
    await other.foodLogDao.softDelete(second.id, later);
    await sync(otherEngine);
    await sync(engine);

    for (final d in [db, other]) {
      final day = await d.foodLogDao.entriesForDate('2026-10-08');
      expect(day.map((r) => (r.id, r.amount, r.kcal)), [(first.id, 2.0, 240)]);
      expect((await d.select(d.waterLogs).get()).single.glasses, 4);
      expect((await d.weightDao.history()).single.kg, 70.5);
    }
    expect((await db.select(db.waterLogs).get()).single.id,
        (await other.select(other.waterLogs).get()).single.id);
  });
}
