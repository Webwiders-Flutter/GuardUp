import 'dart:math' as math;

import '/features/payments/data/models/user_membership.model.dart';

/// Booking pricing helpers for a [UserMembershipModel].
extension UserMembershipX on UserMembershipModel {
  /// Whether the day of [now] is within the membership, both ends included.
  /// Days are on the UTC clock, like the database.
  bool isActiveOn(DateTime now) {
    final utc = now.toUtc();
    final today = DateTime.utc(utc.year, utc.month, utc.day);
    final first = DateTime.utc(startDate.year, startDate.month, startDate.day);
    final last = DateTime.utc(endDate.year, endDate.month, endDate.day);
    return !today.isBefore(first) && !today.isAfter(last);
  }

  /// What this membership takes off a booking of [subtotal], using the plan as
  /// it was bought (percentage with its cap, or a flat amount). Never more
  /// than [subtotal], and `0` if the membership has ended (the profile loaded
  /// when the app opened may be stale) or the snapshot could not be read.
  double discountFor(double subtotal, {DateTime? now}) {
    final plan = planSnapshot;
    if (plan == null || subtotal <= 0) return 0;
    if (!isActiveOn(now ?? DateTime.now())) return 0;
    return math.min(plan.calculateSavings(subtotal), subtotal);
  }
}

/// Same, for a user who may have no active membership.
extension NullableUserMembershipX on UserMembershipModel? {
  double discountFor(double subtotal, {DateTime? now}) =>
      this?.discountFor(subtotal, now: now) ?? 0;
}
