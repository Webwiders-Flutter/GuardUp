import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/core/di/injection_container.dart';
import 'package:quick_container/quick_container.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/membership_plan.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/transaction.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/state/api_state.dart';
import '/features/auth/bloc/auth_bloc.dart';
import '/features/auth/bloc/auth_event.dart';
import '/features/customer/presentation/screens/customer_home.screen.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/misc/app_rich_text.dart';
import '/shared/widgets/misc/skeleton_effect.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../bloc/membership_plans/membership_plans_bloc.dart';
import '../../data/fixtures/payments.fixtures.dart';
import '../../data/models/membership_plan.model.dart';
import '../../data/models/user_membership.model.dart';
import '../widgets/plan_selection_card.dart';
import 'payment_success.screen.dart';
import '/core/extensions/localization.extension.dart';

/// The invocation mode defining header text, badges, and bottom action buttons.
enum MembershipPlanMode {
  /// Invoked during booking / checkout to apply instant discounts.
  @JsonValue('BOOKING')
  booking('BOOKING'),

  /// Invoked from Profile -> Membership Plan to view or upgrade membership.
  @JsonValue('PROFILE')
  profile('PROFILE'),

  /// Invoked right after customer signup & OTP verification to select membership plan.
  @JsonValue('ONBOARDING')
  onboarding('ONBOARDING');

  final String apiValue;

  const MembershipPlanMode(this.apiValue);
}

/// Route arguments for [MembershipPlansScreen].
final class MembershipPlanArgs {
  const MembershipPlanArgs({
    this.mode,
    this.bookingAmount,
    this.operativeName,
    this.activeMembership,
  });

  final MembershipPlanMode? mode;
  final double? bookingAmount;
  final String? operativeName;
  final UserMembershipModel? activeMembership;
}

class MembershipPlansScreen extends StatelessWidget {
  static const route = '/membership-plans';

  final MembershipPlanMode mode;
  final double? bookingAmount;
  final String? operativeName;
  final UserMembershipModel? activeMembership;

  const MembershipPlansScreen({
    super.key,
    this.mode = MembershipPlanMode.profile,
    this.bookingAmount = 240.0,
    this.operativeName = 'Operative Vikram Singh',
    this.activeMembership,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedMembership =
        activeMembership ?? context.read<AuthBloc>().state.activeMembership;

    return BlocProvider(
      create: (_) =>
          sl<MembershipPlansBloc>()
            ..add(MembershipPlansStarted(activeMembership: resolvedMembership)),
      child: _MembershipPlansView(
        mode: mode,
        bookingAmount: bookingAmount,
        operativeName: operativeName,
      ),
    );
  }
}

class _MembershipPlansView extends StatelessWidget {
  final MembershipPlanMode mode;
  final double? bookingAmount;
  final String? operativeName;

  const _MembershipPlansView({
    required this.mode,
    this.bookingAmount,
    this.operativeName,
  });

  void _handleAction(BuildContext context, MembershipPlanModel plan) {
    context.read<MembershipPlansBloc>().add(
      MembershipPlanPurchaseRequested(plan),
    );
  }

  Future<void> _onPurchaseStatus(
    BuildContext context,
    ApiState<UserMembershipModel?> status,
  ) async {
    // Reloading the profile re-evaluates the router, which drops the receipt's
    // arguments: so it waits until the receipt is closed.
    final auth = context.read<AuthBloc>();
    const refreshProfile = AuthProfileRefreshRequested();
    switch (status) {
      case ApiSuccess<UserMembershipModel?>(:final data):
        if (data == null) {
          // Paid, but the webhook has not created the membership yet.
          AppSnackbar.info(context.l10n.membershipPaymentReceived);
          auth.add(refreshProfile);
          return;
        }
        final isOnboarding = mode == MembershipPlanMode.onboarding;
        await context.push(
          PaymentSuccessScreen.route,
          extra: PaymentSuccessArgs(
            transaction: data.paymentTransaction,
            user: auth.state.user,
            // Onboarding goes on to home; otherwise the button closes the receipt.
            nextRoute: isOnboarding ? CustomerHomeScreen.route : null,
          ),
        );
        auth.add(refreshProfile);
        if (context.mounted &&
            mode == MembershipPlanMode.booking &&
            context.canPop()) {
          context.pop();
        }
      case ApiFailure<UserMembershipModel?>():
        AppSnackbar.error(
          context.apiErrorText(
            status.errorOrNull,
            fallback: status.errorMessageOrNull,
          ),
        );
      default:
        break;
    }
  }

  Widget _buildHeader(
    BuildContext context,
    bool isBooking,
    MembershipPlanModel? selectedPlan,
  ) {
    final bool isOnboarding = mode == MembershipPlanMode.onboarding;
    return Padding(
      padding: AppSpacing.sm.bPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppSpacing.xs.h,

          // 1. VIP Membership Top Badge
          Center(
            child: QuickContainer(
              px: AppSpacing.mlg,
              py: AppSpacing.ssm,
              radius: AppRadius.round,
              color: context.colors.surfaceDim,
              border: Border.all(
                color: context.colors.primary.withValues(alpha: 0.5),
                width: 1,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Assets.svg.badge.svg(height: AppSizes.iconXs),
                  AppSpacing.xs.w,
                  Text(
                    context.l10n.vipMembership,
                    style: context.textTheme.labelSmall
                        ?.colour(context.colors.primary)
                        .textSpacing(1.0),
                  ),
                ],
              ),
            ),
          ),
          AppSpacing.md.h,

          // 2. Headline
          Text(
            isOnboarding
                ? context.l10n.selectMembershipPlan
                : context.l10n.unlockInstantSavings,
            textAlign: TextAlign.center,
            style: context.textTheme.headlineMedium?.bold(),
          ),
          AppSpacing.xs.h,

          // 3. Subtitle: the booking being paid for, else the selected plan
          if (!isBooking)
            Text(
              selectedPlan?.summary(context.l10n) ??
                  context.l10n.choosePlanSubtitle,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium
                  ?.colour(context.colors.onSurfaceVariant)
                  .lineHeight(1.35),
            )
          else
            AppRichText(
              textAlign: TextAlign.center,
              spans: [
                AppTextSpan(
                  text: context.l10n.applyInstantTierDiscountsToYour,
                  style: context.textTheme.bodyMedium?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
                AppTextSpan(
                  text: (bookingAmount ?? 240.0).toUsd,
                  style: context.textTheme.bodyMedium?.semiBold(),
                ),
                AppTextSpan(
                  text: context.l10n.bookingWith,
                  style: context.textTheme.bodyMedium?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
                AppTextSpan(
                  text: operativeName ?? 'Operative Vikram Singh',
                  style: context.textTheme.bodyMedium?.semiBold(),
                ),
                AppTextSpan(
                  text: '.',
                  style: context.textTheme.bodyMedium?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          AppSpacing.lg.h,
        ],
      ),
    );
  }

  Widget _buildPlansList(
    BuildContext context, {
    required List<MembershipPlanModel> plans,
    required MembershipPlanModel? selectedPlan,
    required UserMembershipModel? activeMembership,
    required bool isBooking,
    required bool isOnboarding,
    bool isSkeleton = false,
  }) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: context.horizontalEdgeInsets + AppSpacing.md.bPadding,
      itemCount: plans.length + 1,
      separatorBuilder: (context, index) {
        if (index == 0) return const SizedBox.shrink();
        return AppSpacing.md.h;
      },
      itemBuilder: (context, index) {
        if (index == 0) {
          return _buildHeader(context, isBooking, selectedPlan);
        }

        final plan = plans[index - 1];
        final isSelected = selectedPlan?.id == plan.id;
        final isCurrentPlan =
            activeMembership != null && plan.id == activeMembership.planId;
        // While a membership is active, only its own plan can be picked.
        final isDisabled = activeMembership != null && !isCurrentPlan;

        return PlanSelectionCard(
          plan: plan,
          isSelected: isSelected,
          isCurrentPlan: isCurrentPlan,
          validTill: isCurrentPlan ? activeMembership.endDate : null,
          isDisabled: isDisabled,
          bookingAmount: isBooking ? (bookingAmount ?? 240.0) : null,
          onTap: (isSkeleton || isDisabled)
              ? null
              : () => context.read<MembershipPlansBloc>().add(
                  MembershipPlanSelected(plan),
                ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isBooking = mode == MembershipPlanMode.booking;
    final bool isOnboarding = mode == MembershipPlanMode.onboarding;

    return BlocConsumer<MembershipPlansBloc, MembershipPlansState>(
      listenWhen: (previous, current) =>
          previous.purchaseStatus != current.purchaseStatus,
      listener: (context, state) =>
          _onPurchaseStatus(context, state.purchaseStatus),
      builder: (context, state) {
        final isPurchasing = state.purchaseStatus.isLoading;
        final plans = state.plans;
        final isLoading = state.loadStatus.isLoading;
        final selectedPlan = state.selectedPlan;
        final activeMembership = state.activeMembership;
        final hasActiveMembership = state.hasActiveMembership;
        final isCurrent =
            selectedPlan != null && selectedPlan.id == state.activePlanId;

        return Scaffold(
          appBar: AppAppBar.transparent(
            showBackIcon: !isOnboarding,
            actions: const [],
          ),
          body: SafeArea(
            child: RefreshIndicator(
              color: context.colors.primary,
              backgroundColor: context.colors.surface,
              onRefresh: () async {
                final bloc = context.read<MembershipPlansBloc>();
                bloc.add(
                  MembershipPlansStarted(
                    activeMembership: state.activeMembership,
                  ),
                );
                await bloc.stream.firstWhere((s) => !s.loadStatus.isLoading);
              },
              child: (isLoading && plans.isEmpty)
                  ? Skeletonizer(
                      effect: SkeletonEffect.adaptiveShimmer(context),
                      enabled: true,
                      child: _buildPlansList(
                        context,
                        plans: membershipPlanPlaceholders,
                        selectedPlan: membershipPlanPlaceholders.first,
                        activeMembership: null,
                        isBooking: isBooking,
                        isOnboarding: isOnboarding,
                        isSkeleton: true,
                      ),
                    )
                  : (state.loadStatus.isFailure && plans.isEmpty)
                  ? AppStateView.error(
                      message: context.apiErrorText(
                        state.loadStatus.errorOrNull,
                        fallback: state.loadStatus.errorMessageOrNull,
                      ),
                      actionText: context.l10n.retry,
                      onAction: () => context.read<MembershipPlansBloc>().add(
                        MembershipPlansStarted(
                          activeMembership: state.activeMembership,
                        ),
                      ),
                    )
                  : plans.isEmpty
                  ? AppStateView.empty(
                      actionText: context.l10n.retry,
                      onAction: () => context.read<MembershipPlansBloc>().add(
                        MembershipPlansStarted(
                          activeMembership: state.activeMembership,
                        ),
                      ),
                    )
                  : _buildPlansList(
                      context,
                      plans: plans,
                      selectedPlan: selectedPlan,
                      activeMembership: activeMembership,
                      isBooking: isBooking,
                      isOnboarding: isOnboarding,
                    ),
            ),
          ),
          bottomNavigationBar: plans.isEmpty
              ? null
              : SafeArea(
                  child: Padding(
                    padding:
                        context.horizontalEdgeInsets + AppSpacing.md.yPadding,
                    child: (isBooking || isOnboarding)
                        ? Row(
                            children: [
                              Expanded(
                                flex: 6,
                                child: AppButton(
                                  text:
                                      'Apply ${selectedPlan?.title ?? 'Plan'}',
                                  gradient: const LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    colors: [
                                      Color(0xFFE2B755),
                                      Color(0xFFC48E28),
                                    ],
                                  ),
                                  foregroundColor: const Color(0xFF191B23),
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                  height: 52,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFC48E28)
                                          .withValues(alpha: 0.25),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                  trailing: const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: AppSizes.iconSmd,
                                    color: Color(0xFF191B23),
                                  ),
                                  isLoading: isPurchasing,
                                  onPressed:
                                      (selectedPlan != null &&
                                          !hasActiveMembership)
                                      ? () =>
                                            _handleAction(context, selectedPlan)
                                      : null,
                                ),
                              ),
                              AppSpacing.md.w,
                              Expanded(
                                flex: 4,
                                child: AppButton(
                                  text: context.l10n.skip,
                                  backgroundColor: const Color(0xFF262A34),
                                  foregroundColor: Colors.white,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                  height: 52,
                                  onPressed: () =>
                                      context.go(CustomerHomeScreen.route),
                                ),
                              ),
                            ],
                          )
                        : AppButton(
                            text: isCurrent
                                ? context.l10n.currentPlan
                                : context.l10n.purchase,
                            gradient: isCurrent
                                ? null
                                : const LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    colors: [
                                      Color(0xFFE2B755),
                                      Color(0xFFC48E28),
                                    ],
                                  ),
                            foregroundColor: isCurrent
                                ? null
                                : const Color(0xFF191B23),
                            backgroundColor: isCurrent
                                ? context.colors.surfaceContainerHigh
                                : null,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            height: 52,
                            boxShadow: isCurrent
                                ? null
                                : [
                                    BoxShadow(
                                      color: const Color(0xFFC48E28)
                                          .withValues(alpha: 0.25),
                                      blurRadius: 8,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                            trailing: isCurrent
                                ? const Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: AppSizes.iconSmd,
                                  )
                                : const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: AppSizes.iconSmd,
                                    color: Color(0xFF191B23),
                                  ),
                            isLoading: isPurchasing,
                            onPressed:
                                (selectedPlan != null && !hasActiveMembership)
                                ? () => _handleAction(context, selectedPlan)
                                : null,
                          ),
                  ),
                ),
        );
      },
    );
  }
}
