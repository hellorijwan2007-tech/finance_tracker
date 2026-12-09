import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/entities/transaction.dart';
import '../../../data/repositories/transaction_repository.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository();
});

final transactionsViewModelProvider =
    AsyncNotifierProvider<TransactionsViewModel, List<Transaction>>(() {
  return TransactionsViewModel();
});

class TransactionsViewModel extends AsyncNotifier<List<Transaction>> {
  late final TransactionRepository _repository;

  @override
  Future<List<Transaction>> build() async {
    _repository = ref.read(transactionRepositoryProvider);
    await _repository.syncPendingChanges();
    return _repository.getTransactions();
  }

  Future<void> loadTransactions({
    String? search,
    TransactionType? type,
    String? category,
    DateTime? from,
    DateTime? to,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await _repository.syncPendingChanges();
      return _repository.getTransactions(
        search: search,
        type: type,
        category: category,
        from: from,
        to: to,
      );
    });
  }

  Future<void> addTransaction(Transaction transaction) async {
    await _repository.addTransaction(transaction);
    await loadTransactions();
  }

  Future<void> updateTransaction(Transaction transaction) async {
    await _repository.updateTransaction(transaction);
    await loadTransactions();
  }

  Future<void> deleteTransaction(String id) async {
    await _repository.deleteTransaction(id);
    await loadTransactions();
  }
}
