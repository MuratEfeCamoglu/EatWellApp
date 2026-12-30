import 'package:drift/drift.dart';

/// [changes] plus a new `updated_at`: [ms], or one more than the stored
/// value when this phone's clock is behind it. A row pulled from a phone
/// whose clock runs ahead would otherwise look newer than the edit just
/// made here, and the edit would never be sent (CLAUDE.md §13.1).
Insertable<D> stampEdit<D>(
  Insertable<D> changes,
  GeneratedColumn<int> updatedAt,
  int ms,
) =>
    RawValuesInsertable({
      ...changes.toColumns(true),
      updatedAt.name: FunctionCallExpression<int>(
          'max', [Variable(ms), updatedAt + const Constant(1)]),
    });
