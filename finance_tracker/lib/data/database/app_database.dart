import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Owns the on-device SQLite database used by the finance tracker.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  static const _databaseName = 'finance_tracker.db';
  static const _databaseVersion = 3;

  Database? _database;

  Future<Database> get database async {
    final current = _database;
    if (current != null && current.isOpen) return current;
    _database = await _openDatabase();
    return _database!;
  }

  Future<Database> _openDatabase() async {
    final databasesPath = await getDatabasesPath();
    final path = p.join(databasesPath, _databaseName);

    return openDatabase(
      path,
      version: _databaseVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE transactions (
            id TEXT PRIMARY KEY,
            userId TEXT,
            title TEXT NOT NULL,
            amount INTEGER NOT NULL,
            date TEXT NOT NULL,
            type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
            category TEXT NOT NULL,
            note TEXT,
            isSynced INTEGER NOT NULL DEFAULT 0,
            isDeleted INTEGER NOT NULL DEFAULT 0,
            updatedAt INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute(
          'CREATE INDEX transactions_date_index ON transactions(date DESC)',
        );
        await db.execute(
          'CREATE INDEX transactions_category_index ON transactions(category)',
        );
        await db.execute(
          'CREATE INDEX transactions_user_index ON transactions(userId)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE transactions ADD COLUMN note TEXT');
          await db.execute('''
            UPDATE transactions
            SET amount = CAST(ROUND(amount * 100) AS INTEGER)
          ''');
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE transactions ADD COLUMN userId TEXT');
          await db.execute(
            'ALTER TABLE transactions ADD COLUMN isDeleted INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute(
            'ALTER TABLE transactions ADD COLUMN updatedAt INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute('''
            UPDATE transactions
            SET updatedAt = CAST(strftime('%s', date) AS INTEGER) * 1000
          ''');
          await db.execute(
            'CREATE INDEX transactions_user_index ON transactions(userId)',
          );
        }
      },
    );
  }

  Future<void> close() async {
    final current = _database;
    _database = null;
    if (current != null && current.isOpen) await current.close();
  }
}
