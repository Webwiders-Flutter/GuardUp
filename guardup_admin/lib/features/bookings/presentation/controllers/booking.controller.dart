import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_constants.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/core/utils/helpers/pagination.helper.dart';
import '/shared/states/pagination.state.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_filters.model.dart';
import '../../data/repositories/booking.repository.dart';
import '../../di/booking.providers.dart';

/// Paginated admin listing of bookings for one [listKey]: a status tab,
/// optionally scoped to a customer, company or bodyguard.
class BookingController extends AsyncNotifier<PaginationState<BookingModel>> {
  BookingController(this.listKey);

  final BookingListKey listKey;

  BookingRepository get _repository => ref.read(bookingRepositoryProvider);

  String? _currentSearch;

  BookingFilters get _filters => BookingFilters(
    status: listKey.status,
    party: listKey.party,
    search: _currentSearch,
  );

  @override
  FutureOr<PaginationState<BookingModel>> build() {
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

  Future<PaginationState<BookingModel>> _load({
    required int page,
    required int pageSize,
    List<BookingModel>? previous,
  }) async {
    final result = await _repository.getPaginated(
      page: page,
      pageSize: pageSize,
      filters: _filters,
    );

    return PaginationState<BookingModel>(
      items: [...?previous, ...result.data],
      page: page,
      pageSize: pageSize,
      total: result.total,
    );
  }

  /// Deletes the booking (its slots cascade) and drops it from this listing;
  /// other listings reload when their tab is opened. The result carries the
  /// [ApiException] on failure.
  Future<AsyncValue<void>> deleteBooking(String id) async {
    final result = await AsyncValue.guard(
      () => asyncHandler(() => _repository.delete(id)),
    );
    final current = state.value;
    if (!result.hasError && current != null) {
      state = AsyncData(
        current.copyWith(
          items: current.items.where((item) => item.id != id).toList(),
          total: current.total > 0 ? current.total - 1 : 0,
        ),
      );
    }
    return result;
  }
}
