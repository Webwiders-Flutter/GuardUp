import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/withdrawal_status.enum.dart';

part 'withdrawal_request.model.freezed.dart';
part 'withdrawal_request.model.g.dart';

/// One row of `public.withdrawal_requests`: a request to pay the wallet
/// balance out to a bank account. The bank fields are a copy taken when the
/// request was made, so they stay right if the saved account changes.
@freezed
abstract class WithdrawalRequestModel with _$WithdrawalRequestModel {
  const factory WithdrawalRequestModel({
    required String id,
    required String requestNumber,
    required double amount,
    required DateTime createdAt,
    @JsonKey(unknownEnumValue: WithdrawalStatus.pending)
    @Default(WithdrawalStatus.pending)
    WithdrawalStatus status,
    String? rejectionReason,
    required String accountHolder,
    required String bankName,
    required String accountNumber,
    String? branch,
    String? ifscCode,
    DateTime? processedAt,
  }) = _WithdrawalRequestModel;

  factory WithdrawalRequestModel.fromJson(Map<String, dynamic> json) =>
      _$WithdrawalRequestModelFromJson(json);
}
