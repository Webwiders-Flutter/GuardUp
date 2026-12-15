import 'package:equatable/equatable.dart';

import '/core/state/api_state.dart';
import '../../data/models/membership_plan.model.dart';
import '../../data/models/user_membership.model.dart';

class MembershipPlansState extends Equatable {
  const MembershipPlansState({
    this.plans = const [],
    this.selectedPlan,
    this.activeMembership,
    this.loadStatus = const ApiState.initial(),
    this.purchaseStatus = const ApiState.initial(),
  });

  final List<MembershipPlanModel> plans;
  final MembershipPlanModel? selectedPlan;
  final UserMembershipModel? activeMembership;
  final ApiState<void> loadStatus;

  /// Buying a plan. Success holds the new membership, or `null` when the
  /// payment went through but the membership is not visible yet.
  final ApiState<UserMembershipModel?> purchaseStatus;

  /// The plan of [activeMembership]; `null` without one (or if it was deleted).
  String? get activePlanId => activeMembership?.planId;

  /// Whether the user has a membership that has not expired yet.
  bool get hasActiveMembership => activeMembership != null;

  MembershipPlansState copyWith({
    List<MembershipPlanModel>? plans,
    MembershipPlanModel? selectedPlan,
    UserMembershipModel? activeMembership,
    ApiState<void>? loadStatus,
    ApiState<UserMembershipModel?>? purchaseStatus,
  }) {
    return MembershipPlansState(
      plans: plans ?? this.plans,
      selectedPlan: selectedPlan ?? this.selectedPlan,
      activeMembership: activeMembership ?? this.activeMembership,
      loadStatus: loadStatus ?? this.loadStatus,
      purchaseStatus: purchaseStatus ?? this.purchaseStatus,
    );
  }

  @override
  List<Object?> get props => [
    plans,
    selectedPlan,
    activeMembership,
    loadStatus,
    purchaseStatus,
  ];
}
