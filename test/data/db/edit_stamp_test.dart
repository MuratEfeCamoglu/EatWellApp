import 'package:denge/data/db/app_database.dart';
import 'package:denge/data/db/edit_stamp.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<WaterLogRow> editAt(int ms, {required int stored}) async {
    await db.into(db.waterLogs).insert(WaterLogsCompanion.insert(
        id: 'w', createdAt: 1, updatedAt: stored, date: '2026-10-08',
        glasses: 1));
    await db.update(db.waterLogs).write(stampEdit(
        const WaterLogsCompanion(glasses: Value(2)),
        db.waterLogs.updatedAt,
        ms));
    return (await db.select(db.waterLogs).get()).single;
  }

  test('an edit gets the current time and keeps its changes', () async {
    final row = await editAt(500, stored: 100);
    expect((row.updatedAt, row.glasses, row.createdAt), (500, 2, 1));
  });

  test('in the same millisecond it is still later', () async {
    expect((await editAt(100, stored: 100)).updatedAt, 101);
  });

  test('with the clock behind it follows the stored time', () async {
    expect((await editAt(40, stored: 100)).updatedAt, 101);
  });
}
