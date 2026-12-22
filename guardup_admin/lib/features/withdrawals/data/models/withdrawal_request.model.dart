import 'package:freezed_annotation/freezed_annotation.dart';

import '/features/users/data/enums/user_role.enum.dart';
import '../enums/withdrawal_status.enum.dart';

part 'withdrawal_request.model.freezed.dart';
part 'withdrawal_request.model.g.dart';

/// Who asked for a withdrawal, as returned by `list_withdrawal_requests`.
@freezed
abstract class WithdrawalUser with _$WithdrawalUser {
  const factory WithdrawalUser({
    required String id,
    required String name,
    String? email,
    String? phoneCode,
    String? phoneNumber,
    @Default(UserRoleType.customer)
    @JsonKey(unknownEnumValue: UserRoleType.customer)
    UserRoleType role,
    String? profileImageUrl,
  }) = _WithdrawalUser;

  factory WithdrawalUser.fromJson(Map<String, dynamic> json) =>
      _$WithdrawalUserFromJson(json);
}

/// A withdrawal request (`public.withdrawal_requests`) with its user. The bank
/// fields are what the user chose when asking, whatever they saved since.
@freezed
abstract class WithdrawalRequest with _$WithdrawalRequest {
  const factory WithdrawalRequest({
    required String id,
    required String requestNumber,
    required String userId,
    required double amount,
    required DateTime createdAt,
    required WithdrawalUser user,
    @Default('usd') String currency,
    @Default(WithdrawalStatus.pending)
    @JsonKey(unknownEnumValue: WithdrawalStatus.pending)
    WithdrawalStatus status,
    String? rejectionReason,
    String? transactionId,
    required String accountHolder,
    required String bankName,
    required String accountNumber,
    String? branch,
    String? ifscCode,
    DateTime? processedAt,
  }) = _WithdrawalRequest;

  factory WithdrawalRequest.fromJson(Map<String, dynamic> json) =>
      _$WithdrawalRequestFromJson(json);
}
