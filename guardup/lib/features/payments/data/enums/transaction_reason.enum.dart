import 'package:freezed_annotation/freezed_annotation.dart';

/// Specific reason/category for a monetary transaction.
enum TransactionReason {
  @JsonValue('booking_payment')
  bookingPayment('booking_payment', 'Booking Payment'),

  @JsonValue('booking_refund')
  bookingRefund('booking_refund', 'Booking Refund'),

  @JsonValue('booking_payout')
  bookingPayout('booking_payout', 'Booking Earnings'),

  @JsonValue('booking_commission')
  bookingCommission('booking_commission', 'Booking Commission'),

  @JsonValue('promotion_payment')
  promotionPayment('promotion_payment', 'Promotion Payment'),

  @JsonValue('promotion_refund')
  promotionRefund('promotion_refund', 'Promotion Refund'),

  @JsonValue('membership_payment')
  membershipPayment('membership_payment', 'Membership Payment'),

  @JsonValue('registration_payment')
  registrationPayment('registration_payment', 'Registration Fee'),

  @JsonValue('withdrawal')
  withdrawal('withdrawal', 'Withdrawal'),

  @JsonValue('other')
  other('other', 'Other');

  final String apiValue;
  final String label;

  const TransactionReason(this.apiValue, this.label);
}
