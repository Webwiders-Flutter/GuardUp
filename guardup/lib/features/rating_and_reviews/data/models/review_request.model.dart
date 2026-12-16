import 'package:equatable/equatable.dart';

import '/core/constants/api/json_keys.dart';

/// Payload to review a completed booking. The guards, the company and the
/// reviewer's name are filled in by the database from the booking.
class ReviewRequest extends Equatable {
  const ReviewRequest({
    required this.bookingId,
    required this.customerId,
    required this.rating,
    this.reviewText,
  });

  final String bookingId;
  final String customerId;

  /// 1 to 5.
  final int rating;
  final String? reviewText;

  Map<String, dynamic> toJson() {
    final text = reviewText?.trim();
    return {
      JsonKeys.bookingId: bookingId,
      JsonKeys.customerId: customerId,
      JsonKeys.rating: rating,
      if (text != null && text.isNotEmpty) JsonKeys.reviewText: text,
    };
  }

  @override
  List<Object?> get props => [bookingId, customerId, rating, reviewText];
}
