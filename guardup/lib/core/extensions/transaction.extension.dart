import '/features/booking/data/models/booking.model.dart';
import '/features/payments/data/enums/transaction_reference_type.enum.dart';
import '/features/payments/data/enums/transaction_type.enum.dart';
import '/features/payments/data/enums/transaction_reason.enum.dart';
import '/features/payments/data/models/transaction.model.dart';
import '/features/payments/data/models/user_membership.model.dart';

/// Display helpers for [TransactionModel].
extension TransactionModelX on TransactionModel {
  /// The reference the payer can quote: the booking number, a short ad code,
  /// or the stored reference.
  String get referenceLabel {
    final reference = referenceId ?? id;
    return switch (referenceType) {
      TransactionReferenceType.booking => booking?.bookingNumber ?? reference,
      TransactionReferenceType.promotion =>
        '#AD-${reference.split('-').first.toUpperCase()}',
      TransactionReferenceType.membership =>
        '#MB-${reference.split('-').first.toUpperCase()}',
      _ => reference,
    };
  }
}

/// The payment made for a booking.
extension BookingPaymentX on BookingModel {
  TransactionModel get paymentTransaction => TransactionModel(
    id: id,
    amount: totalAmount,
    type: TransactionType.debit,
    title: bookingNumber,
    dateTime: createdAt,
    referenceId: id,
    referenceType: TransactionReferenceType.booking,
    booking: this,
  );
}

/// The payment made for a membership.
extension MembershipPaymentX on UserMembershipModel {
  TransactionModel get paymentTransaction => TransactionModel(
    id: id,
    amount: amount,
    type: TransactionType.debit,
    title: planSnapshot?.name ?? '',
    dateTime: createdAt ?? startDate,
    reason: TransactionReason.membershipPayment,
    referenceId: id,
    referenceType: TransactionReferenceType.membership,
    gateway: paymentIntentId != null ? 'Stripe' : null,
    membership: this,
  );
}
