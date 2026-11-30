import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_constants.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/core/utils/helpers/pagination.helper.dart';
import '/shared/states/pagination.state.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_filters.model.dart';
import '../../data/repositories/booking.repository.dart';
import '../../di/booking.providers.dart';

/// Controller managing paginated bookings state for a given [status] filter.
class BookingController extends AsyncNotifier<PaginationState<BookingModel>> {
  BookingController(this.status);

  final BookingStatus? status;

  BookingRepository get _repository => ref.read(bookingRepositoryProvider);

  BookingFilters _filters = const BookingFilters();
  BookingFilters get filters => _filters;

  String? _currentSearch;
  String? get currentSearch => _currentSearch;

  DateTime? _startDate;
  DateTime? _endDate;

  @override
  FutureOr<PaginationState<BookingModel>> build() {
    _filters = BookingFilters(status: status);
    return asyncHandler(
      () => _load(page: 1, pageSize: AppConstants.paginationLimit),
    );
  }

  Future<void> getPaginatedRecords({
    bool forceRefresh = false,
    String? search,
    DateTime? startDate,
    DateTime? endDate,
    int page = 1,
    int pageSize = AppConstants.paginationLimit,
  }) async {
    if (search != null) {
      _currentSearch = search.trim();
    }
    if (startDate != null) {
      _startDate = startDate;
    }
    if (endDate != null) {
      _endDate = endDate;
    }

    _filters = BookingFilters(
      status: status,
      searchQuery: _currentSearch,
      startDate: _startDate,
      endDate: _endDate,
    );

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

  /// Cancels a booking with reason and updates the listing state locally.
  Future<void> cancelBooking(
    String id, {
    required String reason,
    required String cancelledBy,
  }) async {
    final now = DateTime.now().toUtc();
    await _repository.cancelBooking(
      id,
      reason: reason,
      cancelledBy: cancelledBy,
    );

    updateLocalCancelled(
      id,
      reason: reason,
      cancelledBy: cancelledBy,
      cancelledAt: now,
    );

    // Invalidate details provider so details panel reflects updated status
    ref.invalidate(bookingDetailsProvider(id));
  }

  /// Updates an item locally when cancelled without full network re-fetch.
  void updateLocalCancelled(
    String id, {
    required String reason,
    required String cancelledBy,
    required DateTime cancelledAt,
  }) {
    state.whenData((current) {
      final hasItem = current.items.any((item) => item.id == id);
      if (!hasItem) return;

      // If active filter is a specific non-cancelled status (e.g. Pending, Confirmed),
      // the cancelled item no longer belongs in this tab, so remove it!
      if (status != null && status != BookingStatus.cancelled) {
        final updatedItems = current.items
            .where((item) => item.id != id)
            .toList();
        state = AsyncData(
          current.copyWith(
            items: updatedItems,
            total: current.total > 0 ? current.total - 1 : 0,
          ),
        );
        return;
      }

      // If in 'All' or 'Cancelled' tab, update the item locally in-place
      final updatedItems = current.items.map((item) {
        if (item.id == id) {
          return item.copyWith(
            status: BookingStatus.cancelled,
            cancellationReason: reason,
            cancelledBy: cancelledBy,
            cancelledAt: cancelledAt,
          );
        }
        return item;
      }).toList();

      state = AsyncData(current.copyWith(items: updatedItems));
    });
  }

  /// Permanently deletes a booking and updates the local pagination state.
  Future<void> deleteBooking(String id) async {
    final current = state.value;
    state = const AsyncLoading();

    final result = await AsyncValue.guard(
      () => asyncHandler(() async {
        await _repository.deleteBooking(id);

        final currentItems = current?.items ?? [];
        final updatedItems = currentItems
            .where((item) => item.id != id)
            .toList();

        return (current ?? const PaginationState<BookingModel>()).copyWith(
          items: updatedItems,
          total: current != null && current.total > 0 ? current.total - 1 : 0,
        );
      }),
    );

    if (result.hasError && current != null) {
      state = AsyncData(current.copyWith(hasError: true));
    } else {
      state = result;
    }
  }

  /// Removes a booking from the local pagination state by ID.
  void removeBookingById(String bookingId) {
    state.whenData((current) {
      final hasItem = current.items.any((b) => b.id == bookingId);
      if (!hasItem) return;

      final updatedList = current.items
          .where((booking) => booking.id != bookingId)
          .toList();

      state = AsyncData(
        current.copyWith(
          items: updatedList,
          total: current.total > 0 ? current.total - 1 : 0,
        ),
      );
    });
  }

  /// Forces an instant refresh of current records.
  Future<void> refresh() async {
    await getPaginatedRecords(forceRefresh: true);
  }
}
