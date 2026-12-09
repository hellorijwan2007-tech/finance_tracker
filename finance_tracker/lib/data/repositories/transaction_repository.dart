import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/entities/transaction.dart' as domain;
import '../database/app_database.dart';

/// Offline-first, per-user transaction repository.
///
/// SQLite is the source used by the UI. Firestore is synchronized in the
/// background using users/{uid}/transactions/{transactionId}.
class TransactionRepository {
  TransactionRepository({
    AppDatabase? database,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _database = database ?? AppDatabase.instance,
        _auth = auth,
        _firestore = firestore;

  final AppDatabase _database;
  final FirebaseAuth? _auth;
  final FirebaseFirestore? _firestore;

  FirebaseAuth get _authInstance => _auth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestoreInstance =>
      _firestore ?? FirebaseFirestore.instance;

  String get _uid {
    final uid = _authInstance.currentUser?.uid;
    if (uid == null) {
      throw StateError('Sign in before accessing transactions.');
    }
    return uid;
  }

  CollectionReference<Map<String, dynamic>> _cloudCollection(String uid) =>
      _firestoreInstance
          .collection('users')
          .doc(uid)
          .collection('transactions');

  Future<void> _claimLegacyRows(Database db, String uid) async {
    // Existing installs may contain rows created before accounts existed.
    // The first signed-in account claims these rows once; later accounts
    // can never read them because all queries are scoped by userId.
    await db.update(
      'transactions',
      {'userId': uid, 'isSynced': 0},
      where: 'userId IS NULL',
    );
  }

  Future<List<domain.Transaction>> getTransactions({
    String? search,
    domain.TransactionType? type,
    String? category,
    DateTime? from,
    DateTime? to,
  }) async {
    final uid = _uid;
    final db = await _database.database;
    await _claimLegacyRows(db, uid);
    final clauses = <String>['userId = ?', 'isDeleted = 0'];
    final arguments = <Object?>[uid];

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
      where: clauses.join(' AND '),
      whereArgs: arguments,
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(_rowToEntity).toList();
  }

  domain.Transaction _rowToEntity(Map<String, Object?> row) {
    final rawType = row['type'] as String;
    return domain.Transaction(
      id: row['id'] as String,
      title: row['title'] as String,
      amount: (row['amount'] as num).round(),
      date: DateTime.parse(row['date'] as String),
      type: domain.TransactionType.values.firstWhere(
        (value) => value.name == rawType,
      ),
      category: row['category'] as String,
      note: row['note'] as String?,
    );
  }

  Map<String, Object?> _entityToRow(
    domain.Transaction transaction,
    String uid,
  ) =>
      {
        'id': transaction.id,
        'userId': uid,
        'title': transaction.title,
        'amount': transaction.amount,
        'date': transaction.date.toUtc().toIso8601String(),
        'type': transaction.type.name,
        'category': transaction.category,
        'note': transaction.note,
        'isSynced': 0,
        'isDeleted': 0,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      };

  Future<void> addTransaction(domain.Transaction transaction) async {
    final uid = _uid;
    final db = await _database.database;
    await db.insert(
      'transactions',
      _entityToRow(transaction, uid),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    await syncPendingChanges();
  }

  Future<bool> updateTransaction(domain.Transaction transaction) async {
    final uid = _uid;
    final db = await _database.database;
    final changed = await db.update(
      'transactions',
      _entityToRow(transaction, uid),
      where: 'id = ? AND userId = ?',
      whereArgs: [transaction.id, uid],
    );
    if (changed > 0) await syncPendingChanges();
    return changed > 0;
  }

  Future<bool> deleteTransaction(String id) async {
    final uid = _uid;
    final db = await _database.database;
    // Keep a tombstone so the deletion is propagated to other devices.
    final changed = await db.update(
      'transactions',
      {
        'isDeleted': 1,
        'isSynced': 0,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ? AND userId = ?',
      whereArgs: [id, uid],
    );
    if (changed > 0) await syncPendingChanges();
    return changed > 0;
  }

  /// Pushes local edits/deletions, then pulls newer remote records.
  /// A network failure is intentionally swallowed so local-first usage works
  /// offline; pending rows remain marked unsynced for the next attempt.
  Future<void> syncPendingChanges() async {
    try {
      final user = _authInstance.currentUser;
      if (user == null) return;
      final uid = user.uid;
      final db = await _database.database;
      await _claimLegacyRows(db, uid);

      final pending = await db.query(
        'transactions',
        where: 'userId = ? AND isSynced = 0',
        whereArgs: [uid],
        orderBy: 'updatedAt ASC',
      );

      for (final row in pending) {
        final id = row['id'] as String;
        final payload = <String, dynamic>{
          'id': id,
          'title': row['title'],
          'amount': row['amount'],
          'date': row['date'],
          'type': row['type'],
          'category': row['category'],
          'note': row['note'],
          'deleted': row['isDeleted'] == 1,
          'updatedAt': row['updatedAt'],
        };
        await _cloudCollection(uid).doc(id).set(payload);
        await db.update(
          'transactions',
          {'isSynced': 1},
          where: 'id = ? AND userId = ?',
          whereArgs: [id, uid],
        );
      }

      final snapshot = await _cloudCollection(uid).get();
      for (final document in snapshot.docs) {
        final data = document.data();
        final remoteUpdatedAt = (data['updatedAt'] as num?)?.toInt() ?? 0;
        final localRows = await db.query(
          'transactions',
          where: 'id = ? AND userId = ?',
          whereArgs: [document.id, uid],
          limit: 1,
        );

        if (localRows.isNotEmpty) {
          final local = localRows.first;
          final localUpdatedAt = (local['updatedAt'] as num?)?.toInt() ?? 0;
          if (localUpdatedAt >= remoteUpdatedAt) continue;
        }

        if (data['deleted'] == true) {
          await db.delete(
            'transactions',
            where: 'id = ? AND userId = ?',
            whereArgs: [document.id, uid],
          );
          continue;
        }

        final typeName = data['type'] as String?;
        final validType = domain.TransactionType.values
            .where((value) => value.name == typeName)
            .firstOrNull;
        if (validType == null) continue;

        await db.insert(
          'transactions',
          {
            'id': document.id,
            'userId': uid,
            'title': data['title'] as String? ?? '',
            'amount': (data['amount'] as num?)?.round() ?? 0,
            'date': data['date'] as String? ??
                DateTime.fromMillisecondsSinceEpoch(remoteUpdatedAt)
                    .toUtc()
                    .toIso8601String(),
            'type': validType.name,
            'category': data['category'] as String? ?? 'Other',
            'note': data['note'] as String?,
            'isSynced': 1,
            'isDeleted': 0,
            'updatedAt': remoteUpdatedAt,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    } on FirebaseException {
      // Keep local changes queued. They will retry on the next sync trigger.
    } catch (_) {
      // A malformed remote document must not prevent local transactions
      // from remaining available. Inspect logs during development if needed.
    }
  }
}
