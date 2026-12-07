import 'package:equatable/equatable.dart';

import '../enums/booking_status.enum.dart';

const _sentinel = Object();

/// Filters for booking listings (`BookingRepository.getPaginated`).
class BookingFilters extends Equatable {
  const BookingFilters({
    this.statuses,
    this.customerId,
    this.companyId,
    this.bodyguardId,
    this.isCompleted,
  });

  final List<BookingStatus>? statuses;
  final String? customerId;
  final String? companyId;
  final String? bodyguardId;
  final bool? isCompleted;

  bool get hasActiveFilters =>
      (statuses?.isNotEmpty ?? false) ||
      (customerId != null && customerId!.isNotEmpty) ||
      (companyId != null && companyId!.isNotEmpty) ||
      (bodyguardId != null && bodyguardId!.isNotEmpty) ||
      isCompleted != null;

  BookingFilters copyWith({
    Object? statuses = _sentinel,
    Object? customerId = _sentinel,
    Object? companyId = _sentinel,
    Object? bodyguardId = _sentinel,
    Object? isCompleted = _sentinel,
  }) {
    return BookingFilters(
      statuses: identical(statuses, _sentinel)
          ? this.statuses
          : statuses as List<BookingStatus>?,
      customerId: identical(customerId, _sentinel)
          ? this.customerId
          : customerId as String?,
      companyId: identical(companyId, _sentinel)
          ? this.companyId
          : companyId as String?,
      bodyguardId: identical(bodyguardId, _sentinel)
          ? this.bodyguardId
          : bodyguardId as String?,
      isCompleted: identical(isCompleted, _sentinel)
          ? this.isCompleted
          : isCompleted as bool?,
    );
  }

  @override
  List<Object?> get props => [
    statuses,
    customerId,
    companyId,
    bodyguardId,
    isCompleted,
  ];
}
