import 'package:flutter_test/flutter_test.dart';
import 'package:finance_tracker/domain/entities/transaction.dart';

void main() {
  test('Transaction entity properties test', () {
    final tx = Transaction(
      id: '1',
      title: 'Salary',
      amount: 500000,
      type: TransactionType.income,
      category: 'Income',
      date: DateTime(2025, 1, 1),
      note: 'Monthly',
    );
    expect(tx.id, '1');
    expect(tx.title, 'Salary');
    expect(tx.amount, 500000);
    expect(tx.type, TransactionType.income);
    expect(tx.category, 'Income');
    expect(tx.note, 'Monthly');
  });
}
