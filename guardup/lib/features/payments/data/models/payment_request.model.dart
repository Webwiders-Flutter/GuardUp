import 'package:equatable/equatable.dart';

import '/features/promotions/data/models/promotion_request.model.dart';

/// What the user pays for. The server prices it; the app never sends an amount.
sealed class PaymentRequest extends Equatable {
  const PaymentRequest();

  /// The body for the Edge Function that prices and checks the payment.
  Map<String, dynamic> toJson();

  @override
  List<Object?> get props => [];
}

/// The one-time fee of the signed-in guard or company.
final class RegistrationPayment extends PaymentRequest {
  const RegistrationPayment();

  @override
  Map<String, dynamic> toJson() => {'referenceType': 'registration'};
}

/// A company's new ad, published once it is paid.
final class PromotionPayment extends PaymentRequest {
  const PromotionPayment(this.promotion);

  final PromotionRequest promotion;

  @override
  Map<String, dynamic> toJson() => {
    'referenceType': 'promotion',
    ...promotion.toJson(),
  };

  @override
  List<Object?> get props => [promotion];
}

/// A booking that is already saved as unpaid.
final class BookingPayment extends PaymentRequest {
  const BookingPayment(this.bookingId);

  final String bookingId;

  @override
  Map<String, dynamic> toJson() => {
    'referenceType': 'booking',
    'bookingId': bookingId,
  };

  @override
  List<Object?> get props => [bookingId];
}

/// One month of a membership plan, or the upgrade to it.
final class MembershipPayment extends PaymentRequest {
  const MembershipPayment(this.planId);

  final String planId;

  @override
  Map<String, dynamic> toJson() => {
    'referenceType': 'membership',
    'planId': planId,
  };

  @override
  List<Object?> get props => [planId];
}
