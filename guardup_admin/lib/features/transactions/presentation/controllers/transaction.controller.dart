import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_constants.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/core/utils/helpers/pagination.helper.dart';
import '/shared/states/pagination.state.dart';
import '../../data/models/transaction.model.dart';
import '../../data/models/transaction_filters.model.dart';
import '../../data/repositories/transaction.repository.dart';
import '../../di/transaction.providers.dart';

/// Paginated admin listing of transactions for one [listKey].
class TransactionController
    extends AsyncNotifier<PaginationState<TransactionModel>> {
  TransactionController(this.listKey);

  final TransactionListKey listKey;

  TransactionRepository get _repository =>
      ref.read(transactionRepositoryProvider);

  String? _currentSearch;

  TransactionFilters get _filters => TransactionFilters(
    status: listKey.status,
    reason: listKey.reason,
    scope: listKey.scope,
    search: _currentSearch,
  );

  @override
  FutureOr<PaginationState<TransactionModel>> build() {
    return asyncHandler(
      () => _load(page: 1, pageSize: AppConstants.paginationLimit),
    );
  }

  Future<void> getPaginatedRecords({
    bool forceRefresh = false,
    String? search,
    int page = 1,
    int pageSize = AppConstants.paginationLimit,
  }) async {
    if (search != null) {
      _currentSearch = search.trim();
    }

    final current = state.value;

    if (!forceRefresh && current != null) {
      final hasDataForPage = PaginationHelper.hasCachedPage(
        page: page,
        pageSize: pageSize,
        totalCount: current.total,
        totalItems: current.items.length,
      );

      if (hasDataForPage) {
        state = AsyncData(current.copyWith(page: page, pageSize: pageSize));
        return;
      }
    }

    state = const AsyncLoading();

    final result = await AsyncValue.guard(
      () => asyncHandler(
        () => _load(
          page: page,
          pageSize: pageSize,
          previous: page > 1 ? current?.items : null,
        ),
      ),
    );

    if (result.hasError && current != null) {
      state = AsyncData(current.copyWith(hasError: true));
    } else {
      state = result;
    }
  }

  Future<PaginationState<TransactionModel>> _load({
    required int page,
    required int pageSize,
    List<TransactionModel>? previous,
  }) async {
    final result = await _repository.getPaginated(
      page: page,
      pageSize: pageSize,
      filters: _filters,
    );

    final combined = previous != null
        ? [...previous, ...result.data]
        : result.data;

    return PaginationState<TransactionModel>(
      items: combined,
      total: result.total,
      page: page,
      pageSize: pageSize,
    );
  }

  Future<void> refresh() => getPaginatedRecords(forceRefresh: true);
}
