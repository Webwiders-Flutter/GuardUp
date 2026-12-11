import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/providers/supabase/supabase.provider.dart';
import '/shared/states/pagination.state.dart';
import '../data/models/transaction.model.dart';
import '../data/models/transaction_filters.model.dart';
import '../data/repositories/transaction.repository.dart';
import '../presentation/controllers/transaction.controller.dart';

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(supabaseClientProvider));
});

/// Admin listing of transactions filtered by status, reason, and/or scope.
final transactionControllerProvider =
    AsyncNotifierProvider.family<
      TransactionController,
      PaginationState<TransactionModel>,
      TransactionListKey
    >(TransactionController.new);

/// Total platform earnings from completed admin credits (commissions & fees).
final adminTotalEarningsProvider = FutureProvider.autoDispose<double>((ref) {
  return ref.read(transactionRepositoryProvider).getAdminTotalEarnings();
});
