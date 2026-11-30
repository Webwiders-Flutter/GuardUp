import 'package:flutter/foundation.dart';

import '../enums/booking_status.enum.dart';

const _sentinel = Object();

@immutable
class BookingFilters {
  final BookingStatus? status;
  final String? searchQuery;
  final DateTime? startDate;
  final DateTime? endDate;

  const BookingFilters({
    this.status,
    this.searchQuery,
    this.startDate,
    this.endDate,
  });

  bool get hasActiveFilters =>
      status != null ||
      (searchQuery != null && searchQuery!.trim().isNotEmpty) ||
      startDate != null ||
      endDate != null;

  BookingFilters copyWith({
    Object? status = _sentinel,
    Object? searchQuery = _sentinel,
    Object? startDate = _sentinel,
    Object? endDate = _sentinel,
  }) {
    return BookingFilters(
      status: identical(status, _sentinel)
          ? this.status
          : status as BookingStatus?,
      searchQuery: identical(searchQuery, _sentinel)
          ? this.searchQuery
          : searchQuery as String?,
      startDate: identical(startDate, _sentinel)
          ? this.startDate
          : startDate as DateTime?,
      endDate: identical(endDate, _sentinel)
          ? this.endDate
          : endDate as DateTime?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BookingFilters &&
          runtimeType == other.runtimeType &&
          status == other.status &&
          searchQuery == other.searchQuery &&
          startDate == other.startDate &&
          endDate == other.endDate;

  @override
  int get hashCode => Object.hash(status, searchQuery, startDate, endDate);
}
