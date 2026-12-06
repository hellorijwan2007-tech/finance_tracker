import '../../domain/entities/transaction.dart' as domain;

/// SQLite representation of a transaction, including its local sync state.
class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.date,
    required this.type,
    required this.category,
    this.note,
    this.isSynced = false,
  });

  final String id;
  final String title;

  /// Amount in the smallest currency unit (paisa/cents).
  final int amount;
  final DateTime date;
  final domain.TransactionType type;
  final String category;
  final String? note;
  final bool isSynced;

  factory TransactionModel.fromEntity(domain.Transaction transaction) {
    return TransactionModel(
      id: transaction.id,
      title: transaction.title,
      amount: transaction.amount,
      date: transaction.date,
      type: transaction.type,
      category: transaction.category,
      note: transaction.note,
    );
  }

  domain.Transaction toEntity() {
    return domain.Transaction(
      id: id,
      title: title,
      amount: amount,
      type: type,
      category: category,
      date: date,
      note: note,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'amount': amount,
        'date': date.toUtc().toIso8601String(),
        'type': type.name,
        'category': category,
        'note': note,
        'isSynced': isSynced ? 1 : 0,
      };

  factory TransactionModel.fromMap(Map<String, Object?> map) {
    final rawAmount = map['amount'];
    final rawDate = map['date'];
    final rawType = map['type'];
    final rawSynced = map['isSynced'];

    if (rawAmount is! num || rawDate is! String || rawType is! String) {
      throw const FormatException('Invalid transaction row in local database.');
    }

    return TransactionModel(
      id: map['id'] as String,
      title: map['title'] as String,
      amount: rawAmount.round(),
      date: DateTime.parse(rawDate),
      type: domain.TransactionType.values.firstWhere(
        (value) => value.name == rawType,
        orElse: () => throw FormatException('Unknown transaction type: $rawType'),
      ),
      category: map['category'] as String,
      note: map['note'] as String?,
      isSynced: rawSynced == 1 || rawSynced == true,
    );
  }

  TransactionModel copyWith({
    String? id,
    String? title,
    int? amount,
    DateTime? date,
    domain.TransactionType? type,
    String? category,
    String? note,
    bool? isSynced,
    bool clearNote = false,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      type: type ?? this.type,
      category: category ?? this.category,
      note: clearNote ? null : note ?? this.note,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
