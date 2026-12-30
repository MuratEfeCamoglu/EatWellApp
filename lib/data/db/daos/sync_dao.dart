import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'sync_dao.g.dart';

/// Bookkeeping SQL for cloud sync, shared by every user table: which rows
/// still have to go out, which are confirmed, and what came in.
@DriftAccessor(
    tables: [FoodLogEntries, WaterLogs, WeightEntries, CustomFoods, SyncState])
class SyncDao extends DatabaseAccessor<AppDatabase> with _$SyncDaoMixin {
  SyncDao(super.attachedDatabase);

  /// Up to [limit] rows of [table] never pushed or changed since
  /// (`synced_at IS NULL OR updated_at > synced_at`), oldest change first.
  Future<List<D>> dirtyRows<T extends Table, D>(TableInfo<T, D> table,
      {int limit = 100}) async {
    final rows = await customSelect(
      'SELECT * FROM ${table.actualTableName} '
      'WHERE synced_at IS NULL OR updated_at > synced_at '
      'ORDER BY updated_at LIMIT ?',
      variables: [Variable.withInt(limit)],
      readsFrom: {table},
    ).get();
    return [for (final r in rows) await table.map(r.data)];
  }

  /// Marks the row as being in the cloud — but only if it still has the
  /// [pushedUpdatedAt] that was sent. An edit made while the push was in
  /// flight keeps the row dirty so it goes out next time.
  Future<void> markSynced(
    TableInfo<Table, dynamic> table,
    String id, {
    required int pushedUpdatedAt,
    required int serverUpdatedAt,
  }) =>
      customUpdate(
        'UPDATE ${table.actualTableName} '
        'SET synced_at = ?, server_updated_at = ? '
        'WHERE id = ? AND updated_at = ?',
        variables: [
          Variable.withInt(pushedUpdatedAt),
          Variable.withInt(serverUpdatedAt),
          Variable.withString(id),
          Variable.withInt(pushedUpdatedAt),
        ],
        updates: {table},
      );

  /// Replaces the local water row [localId] with the row the server stored
  /// for that day (another device may have created the day first, under
  /// another id; the newer write already won on the server). Skipped if
  /// the local row changed after [pushedUpdatedAt].
  Future<void> adoptServerWater(
    String localId, {
    required int pushedUpdatedAt,
    required Map<String, Object?> server,
  }) async {
    final serverUpdatedAt = server['updated_at']! as int;
    await (update(waterLogs)
          ..where((t) =>
              t.id.equals(localId) & t.updatedAt.equals(pushedUpdatedAt)))
        .write(WaterLogsCompanion(
      id: Value(server['id']! as String),
      glasses: Value(server['glasses']! as int),
      createdAt: Value(server['created_at']! as int),
      updatedAt: Value(serverUpdatedAt),
      deletedAt: Value(server['deleted_at'] as int?),
      syncedAt: Value(serverUpdatedAt),
      serverUpdatedAt: Value(server['server_updated_at']! as int),
    ));
  }

  /// Largest `server_updated_at` pulled into [table] so far; 0 at first.
  Future<int> pulledUntil(TableInfo<Table, dynamic> table) async =>
      (await (select(syncState)
                ..where((t) => t.entity.equals(table.actualTableName)))
              .getSingleOrNull())
          ?.pulledUntil ??
      0;

  /// Merges one page of server [rows] into [table] and moves its cursor to
  /// [pulledUntil], all in one transaction: an interrupted pull either has
  /// the whole page or fetches it again. Returns how many rows changed.
  ///
  /// The newer `updated_at` wins, so a local edit made meanwhile stays (and
  /// is still sent). Rows already here in this version aren't rewritten;
  /// otherwise every pull would wake the table streams. A deletion of a row
  /// this phone never had is skipped.
  Future<int> applyRemote<D>(
    TableInfo<Table, D> table,
    List<Map<String, Object?>> rows,
    Insertable<D> Function(Map<String, Object?>) fromServer, {
    required int pulledUntil,
  }) {
    // Two phones may create the same day's water under different ids; the
    // day identifies the row and the server's id is adopted.
    final key = table.actualTableName == waterLogs.actualTableName
        ? 'date'
        : 'id';
    final keyColumn = table.columnsByName[key]! as GeneratedColumn<String>;
    return transaction(() async {
      final marks = List.filled(rows.length, '?').join(', ');
      final local = {
        if (rows.isNotEmpty)
          for (final r in await customSelect(
            'SELECT $key AS k, id, updated_at, synced_at, server_updated_at '
            'FROM ${table.actualTableName} WHERE $key IN ($marks)',
            variables: [
              for (final row in rows) Variable.withString(row[key]! as String),
            ],
          ).get())
            r.read<String>('k'): r,
      };
      var changed = 0;
      await batch((b) {
        for (final row in rows) {
          final id = row[key]! as String;
          final mine = local[id];
          final updatedAt = (row['updated_at']! as num).toInt();
          if (mine == null) {
            if (row['deleted_at'] != null) continue;
            b.insert(table, fromServer(row));
          } else {
            final localUpdatedAt = mine.read<int>('updated_at');
            if (updatedAt < localUpdatedAt) continue;
            if (updatedAt == localUpdatedAt &&
                mine.read<String>('id') == row['id'] &&
                mine.read<int?>('synced_at') == updatedAt &&
                mine.read<int?>('server_updated_at') ==
                    (row['server_updated_at']! as num).toInt()) {
              continue;
            }
            b.update(table, fromServer(row),
                where: (_) => keyColumn.equals(id));
          }
          changed++;
        }
      });
      await into(syncState).insertOnConflictUpdate(SyncStateCompanion.insert(
          entity: table.actualTableName, pulledUntil: pulledUntil));
      return changed;
    });
  }
}
