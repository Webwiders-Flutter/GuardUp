import 'package:bloc_concurrency/bloc_concurrency.dart';

import '/shared/bloc/pagination/paginated_bloc.dart';
import '../../data/models/transaction.model.dart';
import '../../data/models/transaction_filters.model.dart';
import '../../data/repositories/transaction.repository.dart';

typedef TransactionsState =
    PaginatedState<TransactionModel, TransactionFilters>;

/// Dispatched when transaction list filters change.
final class TransactionFiltersChanged extends PaginationEvent {
  const TransactionFiltersChanged(this.filters);

  final TransactionFilters filters;

  @override
  List<Object?> get props => [filters];
}

/// Paginated bloc for listing the current user's wallet transactions.
class TransactionsBloc
    extends PaginatedBloc<TransactionModel, TransactionFilters> {
  TransactionsBloc(
    this._repository, {
    required this.getUserId,
    super.initialFilters = const TransactionFilters(),
    super.pageSize,
  }) {
    on<TransactionFiltersChanged>(
      (event, emit) => applyFilters(event.filters, emit),
      transformer: restartable(),
    );
  }

  final TransactionRepository _repository;
  final String? Function() getUserId;

  @override
  Future<({List<TransactionModel> data, int total})> fetchPage({
    required int page,
    required int pageSize,
    required TransactionFilters filters,
    required String search,
  }) async {
    final userId = getUserId();
    if (userId == null || userId.isEmpty) {
      return (data: const <TransactionModel>[], total: 0);
    }

    return _repository.getForUser(
      userId: userId,
      page: page,
      pageSize: pageSize,
      type: filters.type,
      status: filters.status,
      referenceType: filters.referenceType,
      fromDate: filters.fromDate,
      toDate: filters.toDate,
      search: search.isEmpty ? null : search,
    );
  }
}
