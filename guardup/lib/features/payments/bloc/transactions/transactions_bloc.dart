import 'dart:async';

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

/// Paginated bloc for listing the current user's wallet transactions. Leaves
/// out the ones for ads while the admin hides ads.
class TransactionsBloc
    extends PaginatedBloc<TransactionModel, TransactionFilters> {
  TransactionsBloc(
    this._repository, {
    required this.getUserId,
    required this.getShowAds,
    Stream<bool>? showAdsChanges,
    super.initialFilters = const TransactionFilters(),
    super.pageSize,
  }) {
    on<TransactionFiltersChanged>(
      (event, emit) => applyFilters(event.filters, emit),
      transformer: restartable(),
    );
    _showAdsSubscription = showAdsChanges?.listen(
      (_) => add(const PaginationLoadRequested()),
    );
  }

  final TransactionRepository _repository;
  final String? Function() getUserId;
  final bool Function() getShowAds;
  StreamSubscription<bool>? _showAdsSubscription;

  @override
  Future<void> close() async {
    await _showAdsSubscription?.cancel();
    return super.close();
  }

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
      includeAds: getShowAds(),
    );
  }
}
