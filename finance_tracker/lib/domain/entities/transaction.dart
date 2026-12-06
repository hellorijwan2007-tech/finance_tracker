
enum TransactionType {
  income,
  expense,
}

class Transaction {
  final String id;
  final String title;
  final int amount; // Store in paisa, not double
  final TransactionType type;
  final String category;
  final DateTime date;
  final String? note;

  const Transaction({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.category,
    required this.date,
    this.note,
  });
}
