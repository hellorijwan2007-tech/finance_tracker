import 'package:sqflite/sqflite.dart';

import '../../domain/entities/transaction.dart' as domain;
import '../database/app_database.dart';
import '../models/transaction_model.dart';

/// Provides transaction persistence and query operations over the local DB.
class TransactionRepository {
  TransactionRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  Future<List<domain.Transaction>> getTransactions({
    String? search,
    domain.TransactionType? type,
    String? category,
    DateTime? from,
    DateTime? to,
  }) async {
    final db = await _database.database;
    final clauses = <String>[];
    final arguments = <Object?>[];

    final normalizedSearch = search?.trim();
    if (normalizedSearch != null && normalizedSearch.isNotEmpty) {
      clauses.add('(title LIKE ? OR category LIKE ? OR note LIKE ?)');
      final pattern = '%$normalizedSearch%';
      arguments.addAll([pattern, pattern, pattern]);
    }
    if (type != null) {
      clauses.add('type = ?');
      arguments.add(type.name);
    }
    if (category != null && category.trim().isNotEmpty) {
      clauses.add('category = ?');
      arguments.add(category.trim());
    }
    if (from != null) {
      clauses.add('date >= ?');
      arguments.add(from.toUtc().toIso8601String());
    }
    if (to != null) {
      clauses.add('date <= ?');
      arguments.add(to.toUtc().toIso8601String());
    }

    final rows = await db.query(
      'transactions',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: clauses.isEmpty ? null : arguments,
      orderBy: 'date DESC, id DESC',
    );
    return rows.map((row) => TransactionModel.fromMap(row).toEntity()).toList();
  }

  Future<void> addTransaction(domain.Transaction transaction) async {
    final db = await _database.database;
    await db.insert(
      'transactions',
      TransactionModel.fromEntity(transaction).toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<bool> updateTransaction(domain.Transaction transaction) async {
    final db = await _database.database;
    final changed = await db.update(
      'transactions',
      TransactionModel.fromEntity(transaction).toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
    return changed > 0;
  }

  Future<bool> deleteTransaction(String id) async {
    final db = await _database.database;
    final deleted = await db.delete(
      'transactions',
      where: 'id = ?',
      whereArgs: [id],
    );
    return deleted > 0;
  }

  Future<List<domain.Transaction>> getPendingSyncTransactions() async {
    final db = await _database.database;
    final rows = await db.query(
      'transactions',
      where: 'isSynced = ?',
      whereArgs: [0],
      orderBy: 'date ASC, id ASC',
    );
    return rows.map((row) => TransactionModel.fromMap(row).toEntity()).toList();
  }

  Future<void> markTransactionsSynced(Iterable<String> ids) async {
    final transactionIds = ids.toSet().toList();
    if (transactionIds.isEmpty) return;

    final db = await _database.database;
    final batch = db.batch();
    for (final id in transactionIds) {
      batch.update(
        'transactions',
        {'isSynced': 1},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    await batch.commit(noResult: true);
  }
}
