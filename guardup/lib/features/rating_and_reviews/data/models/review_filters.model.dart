import 'package:equatable/equatable.dart';

/// Filters for review listings (`ReviewRepository.getPaginated`).
class ReviewFilters extends Equatable {
  const ReviewFilters({
    this.bodyguardId,
    this.companyId,
    this.bookingId,
    this.customerId,
  });

  /// Reviews that include this guard.
  final String? bodyguardId;

  /// Reviews of this company's bookings.
  final String? companyId;
  final String? bookingId;
  final String? customerId;

  @override
  List<Object?> get props => [bodyguardId, companyId, bookingId, customerId];
}
