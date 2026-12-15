import '/features/membership/data/models/membership_plan.model.dart';
import '/features/users/data/models/user_membership.model.dart';

extension UserMembershipX on UserMembershipModel {
  /// The plan as it was when bought; `null` if the snapshot is not a full plan.
  MembershipPlan? get snapshotPlan {
    try {
      return MembershipPlan.fromJson(planSnapshot);
    } on Object {
      return null;
    }
  }
}
