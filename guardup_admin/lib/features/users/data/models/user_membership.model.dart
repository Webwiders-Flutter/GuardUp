import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/json_converters.dart';
import '/features/membership/data/models/membership_plan.model.dart';
import '../enums/user_membership_status.enum.dart';

part 'user_membership.model.freezed.dart';
part 'user_membership.model.g.dart';

/// A snapshot that cannot be read becomes `null` instead of failing the row.
MembershipPlan? _snapshotFromJson(dynamic json) {
  if (json is! Map) return null;
  try {
    return MembershipPlan.fromJson(Map<String, dynamic>.from(json));
  } on Object {
    return null;
  }
}

/// One row of `user_memberships`: a membership a user bought. Read-only in
/// the admin panel.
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

    /// The plan as it was at purchase time.
    @JsonKey(fromJson: _snapshotFromJson) MembershipPlan? planSnapshot,

    /// An unknown value must never count as usable.
    @Default(UserMembershipStatus.paid)
    @JsonKey(unknownEnumValue: UserMembershipStatus.refunded)
    UserMembershipStatus status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _UserMembershipModel;

  factory UserMembershipModel.fromJson(Map<String, dynamic> json) =>
      _$UserMembershipModelFromJson(json);
}
