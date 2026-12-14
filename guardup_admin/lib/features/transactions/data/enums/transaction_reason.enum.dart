import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// Specific business reason for a transaction (`public.transaction_reason`).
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
  promotionPayment('promotion_payment', 'Advertisement Payment'),

  @JsonValue('promotion_refund')
  promotionRefund('promotion_refund', 'Advertisement Refund'),

  @JsonValue('membership_payment')
  membershipPayment('membership_payment', 'Membership'),

  @JsonValue('registration_payment')
  registrationPayment('registration_payment', 'Registration Fee'),

  @JsonValue('withdrawal')
  withdrawal('withdrawal', 'Withdrawal'),

  @JsonValue('other')
  other('other', 'Other');

  final String apiValue;
  final String label;

  const TransactionReason(this.apiValue, this.label);

  static TransactionReason? fromApi(String? value) {
    final normalized = value?.trim().toLowerCase();
    for (final reason in TransactionReason.values) {
      if (reason.apiValue == normalized) return reason;
    }
    return null;
  }

  IconData get icon {
    switch (this) {
      case TransactionReason.bookingPayment:
        return Icons.payment_rounded;
      case TransactionReason.bookingRefund:
      case TransactionReason.promotionRefund:
        return Icons.replay_rounded;
      case TransactionReason.bookingPayout:
        return Icons.payments_outlined;
      case TransactionReason.bookingCommission:
        return Icons.account_balance_wallet_outlined;
      case TransactionReason.promotionPayment:
        return Icons.campaign_outlined;
      case TransactionReason.membershipPayment:
        return Icons.card_membership_outlined;
      case TransactionReason.registrationPayment:
        return Icons.how_to_reg_outlined;
      case TransactionReason.withdrawal:
        return Icons.account_balance_outlined;
      case TransactionReason.other:
        return Icons.receipt_long_outlined;
    }
  }

  Color color(BuildContext context) {
    final colors = context.colors;
    switch (this) {
      case TransactionReason.bookingPayment:
      case TransactionReason.promotionPayment:
      case TransactionReason.membershipPayment:
        return colors.primary;
      case TransactionReason.bookingPayout:
      case TransactionReason.bookingCommission:
      case TransactionReason.registrationPayment:
        return colors.success;
      case TransactionReason.bookingRefund:
      case TransactionReason.promotionRefund:
      case TransactionReason.withdrawal:
        return colors.warning;
      case TransactionReason.other:
        return colors.info;
    }
  }
}
