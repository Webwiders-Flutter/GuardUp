import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/json_converters.dart';
import '../enums/user_membership_status.enum.dart';
import 'membership_plan.model.dart';

part 'user_membership.model.freezed.dart';
part 'user_membership.model.g.dart';

@freezed
abstract class UserMembershipModel with _$UserMembershipModel {
  const factory UserMembershipModel({
    required String id,
    required String userId,

    /// `null` once the plan was deleted; [planSnapshot] still describes it.
    String? planId,
    @DoubleConverter() required double amount,
    required DateTime startDate,
    required DateTime endDate,

    /// The plan as it was at purchase time. Its discount fields are the ones
    /// this membership gives, whatever the live plan says now.
    @JsonKey(fromJson: membershipPlanFromJson)
    MembershipPlanModel? planSnapshot,

    /// The Stripe payment that bought it.
    String? paymentIntentId,

    /// An unknown value must never count as usable.
    @Default(UserMembershipStatus.paid)
    @JsonKey(unknownEnumValue: UserMembershipStatus.refunded)
    UserMembershipStatus status,

    /// The membership that replaced this one when it was upgraded.
    String? replacedBy,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _UserMembershipModel;

  factory UserMembershipModel.fromJson(Map<String, dynamic> json) =>
      _$UserMembershipModelFromJson(json);
}
