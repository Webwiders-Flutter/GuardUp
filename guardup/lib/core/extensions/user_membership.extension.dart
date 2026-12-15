import 'dart:math' as math;

import '/features/payments/data/models/user_membership.model.dart';

/// Booking pricing helpers for a [UserMembershipModel].
extension UserMembershipX on UserMembershipModel {
  /// What this membership takes off a booking of [subtotal], using the plan as
  /// it was bought (percentage with its cap, or a flat amount). Never more
  /// than [subtotal], and `0` if the snapshot could not be read.
  double discountFor(double subtotal) {
    final plan = planSnapshot;
    if (plan == null || subtotal <= 0) return 0;
    return math.min(plan.calculateSavings(subtotal), subtotal);
  }
}

/// Same, for a user who may have no active membership.
extension NullableUserMembershipX on UserMembershipModel? {
  double discountFor(double subtotal) => this?.discountFor(subtotal) ?? 0;
}
