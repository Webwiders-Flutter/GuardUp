import 'package:equatable/equatable.dart';

import '../../data/models/membership_plan.model.dart';
import '../../data/models/user_membership.model.dart';

abstract class MembershipPlansEvent extends Equatable {
  const MembershipPlansEvent();

  @override
  List<Object?> get props => [];
}

/// Loads active membership plans and selects the default/active plan.
final class MembershipPlansStarted extends MembershipPlansEvent {
  const MembershipPlansStarted({this.activeMembership});

  /// The user's membership that has not expired yet, if any.
  final UserMembershipModel? activeMembership;

  @override
  List<Object?> get props => [activeMembership];
}

/// Selects a membership plan card.
final class MembershipPlanSelected extends MembershipPlansEvent {
  const MembershipPlanSelected(this.plan);

  final MembershipPlanModel plan;

  @override
  List<Object?> get props => [plan];
}

/// Buys [plan] for one month: pays with Stripe, then waits for the membership.
final class MembershipPlanPurchaseRequested extends MembershipPlansEvent {
  const MembershipPlanPurchaseRequested(this.plan);

  final MembershipPlanModel plan;

  @override
  List<Object?> get props => [plan];
}
