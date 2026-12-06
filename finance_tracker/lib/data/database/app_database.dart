import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Owns the on-device SQLite database used by the finance tracker.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  static const _databaseName = 'finance_tracker.db';
  static const _databaseVersion = 2;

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
            title TEXT NOT NULL,
            amount INTEGER NOT NULL,
            date TEXT NOT NULL,
            type TEXT NOT NULL CHECK (type IN ('income', 'expense')),
            category TEXT NOT NULL,
            note TEXT,
            isSynced INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute(
          'CREATE INDEX transactions_date_index ON transactions(date DESC)',
        );
        await db.execute(
          'CREATE INDEX transactions_category_index ON transactions(category)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // Version 1 stored amounts as currency units. Version 2 stores minor
          // units (paisa/cents) as integers to avoid floating-point rounding.
          await db.execute('ALTER TABLE transactions ADD COLUMN note TEXT');
          await db.execute('''
            UPDATE transactions
            SET amount = CAST(ROUND(amount * 100) AS INTEGER)
          ''');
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
