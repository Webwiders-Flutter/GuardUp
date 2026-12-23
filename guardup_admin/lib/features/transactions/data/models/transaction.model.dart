import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/double.jsonconverter.dart';
import '/features/users/data/models/user_model.dart';
import '../enums/transaction_reason.enum.dart';
import '../enums/transaction_reference_type.enum.dart';
import '../enums/transaction_status.enum.dart';
import '../enums/transaction_type.enum.dart';

part 'transaction.model.freezed.dart';
part 'transaction.model.g.dart';

/// A row of `public.transactions` with the owning [user] hydrated by
/// [TransactionRepository].
@freezed
abstract class TransactionModel with _$TransactionModel {
  const factory TransactionModel({
    required String id,
    required String userId,
    @DoubleConverter() @Default(0.0) double amount,
    @Default('usd') String currency,
    @Default(TransactionType.debit)
    @JsonKey(unknownEnumValue: TransactionType.debit)
    TransactionType type,
    @Default(TransactionStatus.completed)
    @JsonKey(unknownEnumValue: TransactionStatus.completed)
    TransactionStatus status,
    @Default(TransactionReason.other)
    @JsonKey(unknownEnumValue: TransactionReason.other)
    TransactionReason reason,
    required String title,
    String? referenceId,
    @JsonKey(unknownEnumValue: TransactionReferenceType.other)
    TransactionReferenceType? referenceType,
    String? gateway,
    String? gatewayId,

    /// Why a withdrawal was rejected; only set when [status] is rejected.
    String? rejectionReason,
    DateTime? createdAt,
    DateTime? updatedAt,
    @JsonKey(includeFromJson: false, includeToJson: false) UserModel? user,
  }) = _TransactionModel;

  factory TransactionModel.fromJson(Map<String, dynamic> json) =>
      _$TransactionModelFromJson(json);
}
