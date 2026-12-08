import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_constants.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/core/utils/helpers/pagination.helper.dart';
import '/shared/states/pagination.state.dart';
import '../../data/models/user_report.model.dart';
import '../../data/models/user_report_filters.model.dart';
import '../../data/repositories/user_report.repository.dart';
import '../../di/user_report.providers.dart';

/// Paginated admin listing of reports for one [listKey]: a status chip, optionally scoped to a booking.
class UserReportController
    extends AsyncNotifier<PaginationState<UserReportModel>> {
  UserReportController(this.listKey);

  final UserReportListKey listKey;

  UserReportRepository get _repository =>
      ref.read(userReportRepositoryProvider);

  String? _currentSearch;

  UserReportFilters get _filters => UserReportFilters(
    status: listKey.status,
    bookingId: listKey.booking?.id,
    search: _currentSearch,
  );

  @override
  FutureOr<PaginationState<UserReportModel>> build() {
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

  Future<PaginationState<UserReportModel>> _load({
    required int page,
    required int pageSize,
    List<UserReportModel>? previous,
  }) async {
    final result = await _repository.getPaginated(
      page: page,
      pageSize: pageSize,
      filters: _filters,
    );

    return PaginationState<UserReportModel>(
      items: [...?previous, ...result.data],
      page: page,
      pageSize: pageSize,
      total: result.total,
    );
  }
}
