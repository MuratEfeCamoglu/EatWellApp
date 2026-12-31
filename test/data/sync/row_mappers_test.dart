import 'dart:io';

import 'package:denge/data/db/app_database.dart';
import 'package:denge/data/sync/row_mappers.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Column names of `create table public.<table> (...)` across all
/// migrations (plus later `add column`s).
Set<String> serverColumns(String table) {
  final sql = Directory('supabase/migrations')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.sql'))
      .map((f) => f.readAsStringSync())
      .join('\n');
  final create = RegExp('create table public\\.$table \\((.*?)\\n\\);',
          dotAll: true)
      .firstMatch(sql)!
      .group(1)!;
  final cols = <String>{
    for (final line in create.split('\n'))
      if (RegExp(r'^\s+([a-z_]+) ').firstMatch(line) case final m?)
        if (!{'unique', 'primary', 'check', 'constraint'}.contains(m.group(1)))
          m.group(1)!,
  };
  for (final m in RegExp('alter table public\\.$table\\s+add column ([a-z_]+)')
      .allMatches(sql)) {
    cols.add(m.group(1)!);
  }
  return cols;
}

void main() {
  for (final table in pushedTables) {
    test('$table: every column the app sends exists on the server', () {
      final server = serverColumns(table);
      expect(server, isNotEmpty);
      final sent = sampleRowKeys(table);
      expect(server.containsAll(sent), isTrue,
          reason: 'unknown: ${sent.difference(server)}');
      expect(sent.contains('user_id'), isFalse);
      expect(sent.contains('server_updated_at'), isFalse);
    });
  }

  test('upsert_water parameters match the RPC signature', () {
    final sql = File('supabase/migrations/20261007140000_initial_schema.sql')
        .readAsStringSync();
    for (final p in waterRpcParams(const {
      'id': 'x', 'date': 'd', 'glasses': 1, 'created_at': 1,
      'updated_at': 1, 'deleted_at': null,
    }).keys) {
      expect(sql, contains(p), reason: p);
    }
  });

  test('server rows survive the way to the phone and back', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    const f = FoodLogRow(
        id: 'f', createdAt: 1, updatedAt: 2, deletedAt: 3, syncedAt: 2,
        serverUpdatedAt: 9, date: '2026-10-08', meal: 'snack', foodName: 'Ayran',
        brand: 'B', servingLabel: '1 bardak', amount: 1.5, kcal: 90,
        proteinG: 4, carbsG: 6.5, fatG: 5, source: 'barcode',
        sourceRef: '869', loggedAt: 7);
    await db.into(db.foodLogEntries).insert(
        foodLogFromServer({...foodLogToServer(f), 'server_updated_at': 9}));
    expect((await db.select(db.foodLogEntries).get()).single, f);

    const c = CustomFoodRow(
        id: 'c', createdAt: 1, updatedAt: 2, syncedAt: 2, serverUpdatedAt: 9,
        name: 'Börek', brand: 'B', servingLabel: '1 dilim', kcalPerServing: 310,
        proteinG: 9, carbsG: 30, fatG: 17, category: 'hamurIsi');
    await db.into(db.customFoods).insert(customFoodFromServer(
        {...customFoodToServer(c), 'server_updated_at': 9}));
    expect((await db.select(db.customFoods).get()).single, c);

    const k = WeightRow(
        id: 'k', createdAt: 1, updatedAt: 2, syncedAt: 2, serverUpdatedAt: 9,
        date: '2026-10-08', kg: 70.5, measuredAt: 4);
    await db.into(db.weightEntries).insert(
        weightFromServer({...weightToServer(k), 'server_updated_at': 9}));
    expect((await db.select(db.weightEntries).get()).single, k);

    const w = WaterLogRow(
        id: 'w', createdAt: 1, updatedAt: 2, syncedAt: 2, serverUpdatedAt: 9,
        date: '2026-10-08', glasses: 5);
    await db.into(db.waterLogs).insert(
        waterFromServer({...waterToServer(w), 'server_updated_at': 9}));
    expect((await db.select(db.waterLogs).get()).single, w);
  });
}
