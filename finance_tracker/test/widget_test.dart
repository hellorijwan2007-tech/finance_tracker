import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:finance_tracker/data/repositories/transaction_repository.dart';
import 'package:finance_tracker/domain/entities/transaction.dart';
import 'package:finance_tracker/features/auth/viewmodels/auth_viewmodel.dart';
import 'package:finance_tracker/main.dart';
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

class FakeFirebaseUser implements User {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Signed-in user can open the finance dashboard',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transactionRepositoryProvider
              .overrideWithValue(MockTransactionRepository()),
          authStateChangesProvider.overrideWith(
            (ref) => Stream<User?>.value(FakeFirebaseUser()),
          ),
        ],
        child: const FinanceTrackerApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Finance Tracker'), findsOneWidget);
    expect(find.text('Test Coffee'), findsOneWidget);
  });

  testWidgets('Signed-out user is shown the login screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authStateChangesProvider.overrideWith(
            (ref) => Stream<User?>.value(null),
          ),
        ],
        child: const FinanceTrackerApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
