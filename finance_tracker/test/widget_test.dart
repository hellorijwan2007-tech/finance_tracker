import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:finance_tracker/main.dart';
import 'package:finance_tracker/domain/entities/transaction.dart';
import 'package:finance_tracker/data/repositories/transaction_repository.dart';
import 'package:finance_tracker/features/transactions/viewmodels/transactions_viewmodel.dart';

class MockTransactionRepository extends TransactionRepository {
  @override
  Future<List<Transaction>> getTransactions({
    String? search,
    TransactionType? type,
    String? category,
    DateTime? from,
    DateTime? to,
  }) async {
    return [
      Transaction(
        id: '1',
        title: 'Test Coffee',
        amount: 500,
        type: TransactionType.expense,
        category: 'Food',
        date: DateTime.now(),
      ),
    ];
  }
}

void main() {
  testWidgets('Finance Tracker app loads and displays transactions', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transactionRepositoryProvider.overrideWithValue(MockTransactionRepository()),
        ],
        child: const FinanceTrackerApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Finance Tracker (MVVM + Riverpod + Sqflite)'), findsOneWidget);
    expect(find.text('Test Coffee'), findsOneWidget);
  });
}
