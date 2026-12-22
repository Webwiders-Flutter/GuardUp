import 'package:freezed_annotation/freezed_annotation.dart';

import '/features/booking/data/models/booking.model.dart';
import '/features/promotions/data/models/promotion.model.dart';
import '../enums/transaction_reason.enum.dart';
import '../enums/transaction_reference_type.enum.dart';
import '../enums/transaction_status.enum.dart';
import '../enums/transaction_type.enum.dart';
import 'user_membership.model.dart';

part 'transaction.model.freezed.dart';
part 'transaction.model.g.dart';

/// Model representing a monetary transaction record in the user's wallet.
@freezed
abstract class TransactionModel with _$TransactionModel {
  const factory TransactionModel({
    required String id,
    required double amount,
    required TransactionType type,
    required String title,
    @JsonKey(name: 'created_at') required DateTime dateTime,
    @Default(TransactionStatus.completed) TransactionStatus status,
    @JsonKey(unknownEnumValue: TransactionReason.other)
    @Default(TransactionReason.other)
    TransactionReason reason,
    String? referenceId,
    @JsonKey(unknownEnumValue: TransactionReferenceType.other)
    TransactionReferenceType? referenceType,
    String? gateway,
    String? gatewayId,

    /// Why a withdrawal was rejected (status `rejected`).
    String? rejectionReason,

    /// The record paid for, matching [referenceType].
    BookingModel? booking,
    PromotionModel? promotion,
    UserMembershipModel? membership,
  }) = _TransactionModel;

  factory TransactionModel.fromJson(Map<String, dynamic> json) =>
      _$TransactionModelFromJson(json);
}
