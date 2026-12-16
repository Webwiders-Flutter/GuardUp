import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:collection/collection.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_durations.dart';
import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/membership_plan.model.dart';
import '../../data/models/membership_upgrade_quote.model.dart';
import '../../data/models/user_membership.model.dart';
import '../../data/repositories/membership_plan.repository.dart';
import '../../data/repositories/user_membership.repository.dart';
import '../../data/services/stripe_payment.service.dart';
import 'membership_plans_event.dart';
import 'membership_plans_state.dart';

export 'membership_plans_event.dart';
export 'membership_plans_state.dart';

/// Loads and manages selection for VIP membership plans (`public.membership_plans`).
class MembershipPlansBloc
    extends Bloc<MembershipPlansEvent, MembershipPlansState> {
  MembershipPlansBloc(
    this._repository,
    this._userMembershipRepository,
    this._stripePaymentService, {
    this.pollAttempts = 10,
    this.pollInterval = AppDurations.poll,
  }) : super(const MembershipPlansState()) {
    on<MembershipPlansStarted>(_onStarted, transformer: restartable());
    on<MembershipPlanSelected>(_onPlanSelected);
    on<MembershipPlanPurchaseRequested>(
      _onPurchaseRequested,
      transformer: droppable(),
    );
  }

  final MembershipPlanRepository _repository;
  final UserMembershipRepository _userMembershipRepository;
  final StripePaymentService _stripePaymentService;

  /// How often (and how many times) to look for the membership the webhook
  /// creates after a payment.
  final int pollAttempts;
  final Duration pollInterval;

  Future<void> _onStarted(
    MembershipPlansStarted event,
    Emitter<MembershipPlansState> emit,
  ) async {
    emit(
      state.copyWith(
        activeMembership: event.activeMembership,
        loadStatus: const ApiState.loading(),
      ),
    );

    try {
      final plans = await asyncHandler(() => _repository.getActive());
      final activeMembership = event.activeMembership ?? state.activeMembership;
      final selected = _resolveDefaultSelection(
        plans,
        activeMembership?.planId,
      );
      final quotes = activeMembership == null
          ? const <MembershipUpgradeQuote>[]
          : await _loadUpgradeQuotes();
      emit(
        MembershipPlansState(
          plans: plans,
          selectedPlan: selected,
          activeMembership: activeMembership,
          upgradeQuotes: quotes,
          loadStatus: const ApiState.success(null),
        ),
      );
    } on ApiException catch (e) {
      emit(state.copyWith(loadStatus: ApiState.failure(e.message, error: e)));
    }
  }

  void _onPlanSelected(
    MembershipPlanSelected event,
    Emitter<MembershipPlansState> emit,
  ) {
    emit(state.copyWith(selectedPlan: event.plan));
  }

  Future<void> _onPurchaseRequested(
    MembershipPlanPurchaseRequested event,
    Emitter<MembershipPlansState> emit,
  ) async {
    emit(state.copyWith(purchaseStatus: const ApiState.loading()));

    try {
      final payment = await asyncHandler(
        () => _stripePaymentService.payForMembership(event.plan.id),
      );
      if (payment.cancelled) {
        emit(state.copyWith(purchaseStatus: const ApiState.initial()));
        return;
      }

      final intentId = payment.paymentIntentId;
      final membership = intentId == null
          ? null
          : await _waitForMembership(intentId);

      emit(
        state.copyWith(
          activeMembership: membership,
          // Prices were for the old plan; they are loaded again next time.
          upgradeQuotes: membership == null ? null : const [],
          purchaseStatus: ApiState.success(membership),
        ),
      );
    } on ApiException catch (e) {
      emit(
        state.copyWith(purchaseStatus: ApiState.failure(e.message, error: e)),
      );
    }
  }

  /// The webhook creates the membership a moment after the payment, so look
  /// for it a few times. `null` if it is not there yet.
  Future<UserMembershipModel?> _waitForMembership(String intentId) async {
    for (var attempt = 0; attempt < pollAttempts; attempt++) {
      final membership = await asyncHandler(
        () => _userMembershipRepository.getByPaymentIntent(intentId),
      );
      if (membership != null) return membership;
      await Future<void>.delayed(pollInterval);
    }
    return null;
  }

  /// Without prices no plan can be upgraded to, but the screen still works.
  Future<List<MembershipUpgradeQuote>> _loadUpgradeQuotes() async {
    try {
      return await asyncHandler(_userMembershipRepository.getUpgradeQuotes);
    } on ApiException {
      return const [];
    }
  }

  MembershipPlanModel? _resolveDefaultSelection(
    List<MembershipPlanModel> plans,
    String? activeId,
  ) {
    if (plans.isEmpty) return null;
    if (activeId != null && activeId.isNotEmpty) {
      final active = plans.firstWhereOrNull((p) => p.id == activeId);
      if (active != null) return active;
    }
    return plans.firstWhereOrNull((p) => p.isPopular) ?? plans.first;
  }
}
