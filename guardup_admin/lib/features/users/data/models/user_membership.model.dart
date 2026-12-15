import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/json_converters.dart';

part 'user_membership.model.freezed.dart';
part 'user_membership.model.g.dart';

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

    /// Copy of the `membership_plans` row at purchase time.
    required Map<String, dynamic> planSnapshot,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _UserMembershipModel;

  factory UserMembershipModel.fromJson(Map<String, dynamic> json) =>
      _$UserMembershipModelFromJson(json);
}
