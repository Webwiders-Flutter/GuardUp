import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_constants.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/core/utils/helpers/pagination.helper.dart';
import '/shared/states/pagination.state.dart';
import '../../data/models/withdrawal_filters.model.dart';
import '../../data/models/withdrawal_request.model.dart';
import '../../data/repositories/withdrawal.repository.dart';
import '../../di/withdrawal.providers.dart';

/// Paginated admin listing of withdrawal requests for one [listKey], and the
/// accept / reject actions.
class WithdrawalController
    extends AsyncNotifier<PaginationState<WithdrawalRequest>> {
  WithdrawalController(this.listKey);

  final WithdrawalListKey listKey;

  WithdrawalRepository get _repository =>
      ref.read(withdrawalRepositoryProvider);

  String? _currentSearch;

  WithdrawalFilters get _filters =>
      WithdrawalFilters(status: listKey.status, search: _currentSearch);

  @override
  FutureOr<PaginationState<WithdrawalRequest>> build() {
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

    // If data is already available for the requested page, skip the API call.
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

  Future<PaginationState<WithdrawalRequest>> _load({
    required int page,
    required int pageSize,
    List<WithdrawalRequest>? previous,
  }) async {
    final result = await _repository.getPaginated(
      page: page,
      pageSize: pageSize,
      filters: _filters,
    );

    return PaginationState<WithdrawalRequest>(
      items: [...?previous, ...result.data],
      page: page,
      pageSize: pageSize,
      total: result.total,
    );
  }

  /// Accepts a pending request. Returns the error when it failed, else `null`.
  Future<Object?> accept(String id) => _settle(() => _repository.accept(id));

  /// Rejects a pending request with [reason]. Returns the error when it
  /// failed, else `null`.
  Future<Object?> reject(String id, String reason) =>
      _settle(() => _repository.reject(id, reason));

  /// Runs the action, then reloads the first page. A failed action leaves the
  /// table as it was and returns its error for the screen to show.
  Future<Object?> _settle(Future<void> Function() action) async {
    try {
      await asyncHandler(action);
    } catch (error) {
      return error;
    }
    await getPaginatedRecords(forceRefresh: true);
    return null;
  }
}
