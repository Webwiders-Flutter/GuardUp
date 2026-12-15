import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/extensions/transaction.extension.dart';
import '/core/extensions/membership_plan.extension.dart';
import '/features/payments/data/models/membership_plan.model.dart';
import '/core/extensions/user_membership.extension.dart';
import '/core/state/api_state.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/booking/bloc/booking_action/booking_action_cubit.dart';
import '/features/booking/data/models/booking.model.dart';
import '/features/booking/data/models/create_booking_request.model.dart';
import '/features/company/company.dart';
import '/features/customer/presentation/screens/search_bodyguards.screen.dart';
import '/features/payments/presentation/screens/payment_success.screen.dart';
import '/features/settings/settings.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/models/geo_point.model.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/booking.extension.dart';
import '/features/booking/bloc/booking_period/booking_period_cubit.dart';
import '/features/booking/data/models/booking_period.model.dart';
import '/core/utils/booking_coverage.dart';
import '../widgets/billing_breakdown_sheet.widget.dart';
import '../widgets/guard_busy_popup.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_sheet.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '/shared/widgets/state/app_state_view.dart';

/// Typed route arguments for [CompanyGuardSelectionScreen].
class CompanyGuardSelectionArgs {
  const CompanyGuardSelectionArgs({
    this.company,
    required this.period,
    required this.address,
    this.latitude,
    this.longitude,
    this.initialBodyguard,
  });

  final CompanyModel? company;
  final BookingPeriod period;
  final String address;
  final double? latitude;
  final double? longitude;
  final BodyGuardModel? initialBodyguard;
}

/// Step 2 of company booking: pick one or more guards free for the selected
/// period and confirm the booking.
class CompanyGuardSelectionScreen extends StatelessWidget {
  static const route = '/company-guard-selection';

  const CompanyGuardSelectionScreen({super.key, required this.args});

  final CompanyGuardSelectionArgs args;

  @override
  Widget build(BuildContext context) {
    final companyId = args.company?.id ?? args.initialBodyguard?.companyId;
    final lat = args.latitude;
    final lng = args.longitude;
    final bookingArea = lat != null && lng != null
        ? GeoPlace(label: args.address, point: GeoPoint(lat, lng))
        : null;

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<BodyguardsBloc>(
            param1: BodyguardFilters(
              companyIds: companyId == null ? null : [companyId],
              ownership: BodyguardOwnership.companyManaged,
              statuses: const [UserStatus.active],
              excludeExpiredDocuments: true,
              period: args.period,
            ).withArea(bookingArea),
          )..add(const PaginationLoadRequested()),
        ),
        BlocProvider(create: (_) => sl<BookingActionCubit>()),
        BlocProvider(create: (_) => sl<BookingPeriodCubit>()),
      ],
      child: _CompanyGuardSelectionView(args: args),
    );
  }
}

class _CompanyGuardSelectionView extends StatefulWidget {
  const _CompanyGuardSelectionView({required this.args});

  final CompanyGuardSelectionArgs args;

  @override
  State<_CompanyGuardSelectionView> createState() =>
      _CompanyGuardSelectionViewState();
}

class _CompanyGuardSelectionViewState
    extends State<_CompanyGuardSelectionView> {
  final _searchController = TextEditingController();
  final _selectedGuardsNotifier = ValueNotifier<Map<String, BodyGuardModel>>(
    {},
  );
  final _initialGuardMissingNotifier = ValueNotifier<bool>(false);

  Timer? _searchDebounce;
  late final PaginationController<BodyGuardModel> _paginationController;
  bool _hasCheckedInitialGuard = false;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<BodyguardsBloc>();
    _paginationController = PaginationController<BodyGuardModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async => bloc.add(const PaginationLoadRequested()),
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    final term = _searchController.text.trim();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(AppDurations.slow, () {
      if (!mounted) return;
      context.read<BodyguardsBloc>().add(PaginationSearchChanged(term));
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _paginationController.dispose();
    _searchController.dispose();
    _selectedGuardsNotifier.dispose();
    _initialGuardMissingNotifier.dispose();
    super.dispose();
  }

  bool _isChecking = false;

  void _toggleGuard(BodyGuardModel guard, {bool? forceSelected}) {
    final updated = Map<String, BodyGuardModel>.from(
      _selectedGuardsNotifier.value,
    );
    final shouldSelect = forceSelected ?? !updated.containsKey(guard.id);
    if (shouldSelect) {
      updated[guard.id] = guard;
    } else {
      updated.remove(guard.id);
    }
    _selectedGuardsNotifier.value = updated;
  }

  Future<void> _handleBook(List<BodyGuardModel> selectedGuards) async {
    if (selectedGuards.isEmpty) {
      AppSnackbar.error(context.l10n.pleaseSelectAtLeastOneBodyguard);
      return;
    }

    final user = context.read<AuthBloc>().state.user;
    final customerId = user?.id ?? '';
    final cubit = context.read<BookingActionCubit>();
    if (customerId.isEmpty || cubit.state.isLoading) return;

    if (_isChecking) return;
    _isChecking = true;
    final period = widget.args.period;
    try {
      // Someone may have booked a guard since the list was loaded.
      final busy = await context.read<BookingPeriodCubit>().busyPeriods(
        bodyguardIds: [for (final guard in selectedGuards) guard.id],
        period: period,
      );
      if (!mounted) return;
      final problems = <String, List<ShiftProblem>>{};
      for (final guard in selectedGuards) {
        // Availability was checked by the search.
        final days = BookingCoverage.problems(
          period: period,
          availabilities: null,
          busy: busy.where((slot) => slot.bodyguardId == guard.id),
        );
        if (days.isNotEmpty) problems[guard.name] = days;
      }
      if (problems.isNotEmpty) {
        await showGuardBusyPopup(context, period: period, problems: problems);
        return;
      }
    } on ApiException catch (e) {
      if (mounted) {
        AppSnackbar.error(context.apiErrorText(e, fallback: e.message));
      }
      return;
    } finally {
      _isChecking = false;
    }

    final settings = context.read<AdminSettingsCubit>().settings;
    final request = buildCreateBookingRequest(
      customerId: customerId,
      bodyguards: selectedGuards,
      companyId:
          widget.args.company?.id ?? widget.args.initialBodyguard?.companyId,
      period: period,
      discountAmount:
          user?.currentMembership.discountFor(
            selectedGuards.fold<double>(0, (sum, g) => sum + g.hourlyRate) *
                period.totalHours,
          ) ??
          0,
      taxPercent: settings.taxPercentage,
      platformCommissionPercent: settings.adminCommissionPercentage,
      address: widget.args.address,
      latitude: widget.args.latitude,
      longitude: widget.args.longitude,
    );

    await cubit.createBooking(request);
    final booking = cubit.state.dataOrNull;
    if (booking == null || !mounted) return;

    await context.push(
      PaymentSuccessScreen.route,
      extra: PaymentSuccessArgs(
        transaction: booking.paymentTransaction,
        user: user,
        buttonText: context.l10n.goBack,
      ),
    );
    // Booked: tells the booking form to close as well.
    if (mounted) context.pop(true);
  }

  void _showPaymentSummarySheet(List<BodyGuardModel> selectedGuards) {
    if (selectedGuards.isEmpty) {
      AppSnackbar.error(context.l10n.pleaseSelectAtLeastOneBodyguard);
      return;
    }

    final primaryRate = selectedGuards.fold<double>(
      0.0,
      (sum, g) => sum + g.hourlyRate,
    );
    final operativeCost = primaryRate * widget.args.period.totalHours;
    final taxPercent = context
        .read<AdminSettingsCubit>()
        .settings
        .taxPercentage;
    final membership = context.read<AuthBloc>().state.activeMembership;
    final discountAmount = membership.discountFor(operativeCost);
    final taxAmount = (operativeCost - discountAmount) * (taxPercent / 100.0);
    final totalAmount = operativeCost - discountAmount + taxAmount;

    AppSheet.show<void>(
      context: context,
      title: context.l10n.paymentSummary,
      action: AppSheetHeaderAction.close,
      child: _PaymentSummaryCard(
        period: widget.args.period,
        guards: selectedGuards,
        primaryRate: primaryRate,
        operativeCost: operativeCost,
        discountAmount: discountAmount,
        plan: membership?.planSnapshot,
        taxPercent: taxPercent,
        taxAmount: taxAmount,
        totalAmount: totalAmount,
      ),
      bottom: Padding(
        padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
        child: AppButton(
          text: context.l10n.confirmAndBook,
          type: ButtonType.primary,
          trailing: Icon(
            Icons.arrow_forward_rounded,
            size: AppSizes.iconSm,
            color: context.colors.onPrimary,
          ),
          onPressed: () {
            context.pop();
            _handleBook(selectedGuards);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<BookingActionCubit, ApiState<BookingModel>>(
      listener: (context, state) {
        if (state.isFailure) {
          AppSnackbar.error(
            context.apiErrorText(
              state.errorOrNull,
              fallback: state.errorMessageOrNull,
            ),
          );
        }
      },
      child: BlocListener<BodyguardsBloc, BodyguardsState>(
        listenWhen: (previous, current) =>
            previous.pagination != current.pagination,
        listener: (context, state) {
          final pagination = state.pagination;
          _paginationController.updateState(pagination);

          final initial = widget.args.initialBodyguard;
          if (!_hasCheckedInitialGuard &&
              initial != null &&
              pagination.status.isSuccess) {
            _hasCheckedInitialGuard = true;
            final matched = pagination.items.cast<BodyGuardModel?>().firstWhere(
              (g) => g?.id == initial.id,
              orElse: () => null,
            );
            if (matched != null) {
              _toggleGuard(matched, forceSelected: true);
              _initialGuardMissingNotifier.value = false;
            } else {
              _initialGuardMissingNotifier.value = true;
            }
          }
        },
        child: Scaffold(
          appBar: AppAppBar.transparent(
            title: context.l10n.selectGuards,
            showBackIcon: true,
          ),
          bottomNavigationBar: _StickyBookingBar(
            selectedGuardsNotifier: _selectedGuardsNotifier,
            period: widget.args.period,
            onShowSummary: _showPaymentSummarySheet,
          ),
          body: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding:
                      context.horizontalEdgeInsets + AppSpacing.sm.tPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _PeriodSummaryCard(
                        period: widget.args.period,
                        onEdit: () => context.pop(),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: _initialGuardMissingNotifier,
                        builder: (context, isMissing, _) {
                          final name = widget.args.initialBodyguard?.name;
                          if (!isMissing || name == null || name.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: AppSpacing.sm.tPadding,
                            child: QuickContainer(
                              px: AppSpacing.md,
                              py: AppSpacing.sm,
                              radius: AppRadius.md,
                              color: context.colors.warningContainer,
                              borderColor: context.colors.warning.withValues(
                                alpha: 0.4,
                              ),
                              borderWidth: 1,
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.info_outline_rounded,
                                    size: AppSizes.iconSm,
                                    color: context.colors.warning,
                                  ),
                                  AppSpacing.sm.w,
                                  Expanded(
                                    child: Text(
                                      context.l10n.guardUnavailableForPeriod(
                                        name,
                                      ),
                                      style: context.textTheme.bodySmall
                                          ?.medium()
                                          .colour(context.colors.onSurface),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      AppSpacing.md.h,
                      AppTextField.search(
                        controller: _searchController,
                        size: AppInputSize.small,
                        decoration: InputDecoration(
                          hintText: context.l10n.searchBodyguardsNearYou,

                          suffixIcon: Builder(
                            builder: (context) {
                              final hasFilters = context
                                  .select<BodyguardsBloc, bool>(
                                    (bloc) => bloc.state.filters.hasUserFilters(
                                      ignoreCompany: true,
                                      ignoreArea: true,
                                      baselineAvailability:
                                          BodyguardAvailabilityStatus.available,
                                    ),
                                  );
                              return Padding(
                                padding: AppSpacing.sm.allPadding,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    QuickContainer(
                                      onTap: () async {
                                        final currentFilters = context
                                            .read<BodyguardsBloc>()
                                            .state
                                            .filters;
                                        final updatedFilters = await context
                                            .push<BodyguardFilters>(
                                              SearchBodyguardsScreen.route,
                                              extra: SearchBodyguardsArgs(
                                                initialFilters: currentFilters,
                                                returnResult: true,
                                                lockCompany: true,
                                                lockArea:
                                                    currentFilters.area != null,
                                                lockAvailability: true,
                                              ),
                                            );
                                        if (updatedFilters != null &&
                                            context.mounted) {
                                          context.read<BodyguardsBloc>().add(
                                            BodyguardsFiltersChanged(
                                              updatedFilters
                                                  .copyWith(
                                                    period:
                                                        currentFilters.period,
                                                    ownership: currentFilters
                                                        .ownership,
                                                    companyIds: currentFilters
                                                        .companyIds,
                                                    availability: currentFilters
                                                        .availability,
                                                  )
                                                  .withArea(
                                                    currentFilters.area,
                                                  ),
                                            ),
                                          );
                                        }
                                      },
                                      w: AppSizes.buttonSm,
                                      h: AppSizes.buttonSm,
                                      radius: AppRadius.md,
                                      color: context.colors.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      border: Border.all(
                                        color: context.colors.primary
                                            .withValues(alpha: 0.35),
                                        width: 1.0,
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.tune_rounded,
                                        color: context.colors.primary,
                                        size: AppSizes.iconSm,
                                      ),
                                    ),
                                    if (hasFilters)
                                      Positioned(
                                        top: -2,
                                        right: -2,
                                        child: Container(
                                          width: AppSpacing.sm,
                                          height: AppSpacing.sm,
                                          decoration: BoxDecoration(
                                            color: context.colors.primary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: AppRadius.xl.toBorderRadius,
                            borderSide: BorderSide(
                              color: context.colors.outlineVariant,
                            ),
                          ),
                          fillColor: context.colors.onPrimary,
                        ),
                        style: TextStyle(color: context.colors.onSurface),
                      ),
                      AppSpacing.sm.h,
                    ],
                  ),
                ),
                Expanded(
                  child: AppPagination<BodyGuardModel>.list(
                    controller: _paginationController,
                    padding:
                        context.horizontalEdgeInsets + AppSpacing.md.yPadding,
                    initialLoaderBuilder: (_) =>
                        const BodyGuardListSkeleton(itemCount: 4),
                    separatorBuilder: (context, index) => AppSpacing.md.h,
                    errorBuilder: (context, errorMessage) => AppStateView.error(
                      message: errorMessage ?? context.l10n.somethingWentWrong,
                      onAction: () => context.read<BodyguardsBloc>().add(
                        const PaginationLoadRequested(),
                      ),
                    ),
                    emptyBuilder: (context) => AppStateView.empty(
                      message: context.l10n.noGuardsFreeForPeriod,
                      subtitle: context.l10n.noGuardsFreeForPeriodHint,
                      actionText: context.l10n.changeDates,
                      onAction: () => context.pop(),
                    ),
                    itemBuilder: (context, guard, index) {
                      return ValueListenableBuilder<
                        Map<String, BodyGuardModel>
                      >(
                        valueListenable: _selectedGuardsNotifier,
                        builder: (context, selectedMap, _) {
                          return BodyGuardCard(
                            bodyguard: guard,
                            // Distances from the booking location.
                            distanceOrigin: context
                                .read<BodyguardsBloc>()
                                .state
                                .filters
                                .area
                                ?.point,
                            // The search only returns free guards.
                            availabilityStatus:
                                BodyguardAvailabilityStatus.available,
                            isSelected: selectedMap.containsKey(guard.id),
                            onSelectedChanged: (selected) =>
                                _toggleGuard(guard, forceSelected: selected),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodSummaryCard extends StatelessWidget {
  const _PeriodSummaryCard({required this.period, required this.onEdit});

  final BookingPeriod period;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return WrapperCard(
      padding: AppSpacing.md.allPadding,
      child: Row(
        children: [
          QuickContainer(
            p: AppSpacing.sm,
            radius: AppRadius.md,
            color: context.colors.primary.withValues(alpha: 0.12),
            child: Icon(
              Icons.calendar_today_rounded,
              size: AppSizes.iconMd,
              color: context.colors.primary,
            ),
          ),
          AppSpacing.md.w,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.l10n.bookingPeriod,
                  style: context.textTheme.titleSmall?.semiBold().colour(
                    context.colors.onSurface,
                  ),
                ),
                AppSpacing.xxs.h,
                Text(
                  period.label(context),
                  style: context.textTheme.bodySmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.sm.w,
          QuickContainer(
            px: AppSpacing.md,
            py: AppSpacing.xs,
            radius: AppRadius.full,
            color: context.colors.primary.withValues(alpha: 0.12),
            borderColor: context.colors.primary.withValues(alpha: 0.4),
            borderWidth: 1,
            onTap: onEdit,
            child: Text(
              context.l10n.edit,
              style: context.textTheme.labelMedium?.semiBold().colour(
                context.colors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StickyBookingBar extends StatelessWidget {
  const _StickyBookingBar({
    required this.selectedGuardsNotifier,
    required this.period,
    required this.onShowSummary,
  });

  final ValueNotifier<Map<String, BodyGuardModel>> selectedGuardsNotifier;
  final BookingPeriod period;
  final ValueChanged<List<BodyGuardModel>> onShowSummary;

  @override
  Widget build(BuildContext context) {
    final taxPercent = context.select<AdminSettingsCubit, double>(
      (c) => c.settings.taxPercentage,
    );

    final isBooking = context.select<BookingActionCubit, bool>(
      (c) => c.state.isLoading,
    );

    return ValueListenableBuilder<Map<String, BodyGuardModel>>(
      valueListenable: selectedGuardsNotifier,
      builder: (context, selectedMap, _) {
        final selectedGuards = selectedMap.values.toList();
        final primaryRate = selectedGuards.fold<double>(
          0.0,
          (sum, g) => sum + g.hourlyRate,
        );
        final operativeCost = primaryRate * period.totalHours;
        final discountAmount = context.select<AuthBloc, double>(
          (b) => b.state.activeMembership.discountFor(operativeCost),
        );
        final totalAmount =
            (operativeCost - discountAmount) * (1 + taxPercent / 100.0);

        return QuickContainer(
          color: context.colors.surfaceContainer,
          borderColor: context.colors.outlineVariant,
          borderWidth: 0.5,
          child: SafeArea(
            top: false,
            child: Padding(
              padding:
                  context.horizontalEdgeInsets +
                  const EdgeInsets.only(
                    top: AppSpacing.sm,
                    bottom: AppSpacing.md,
                  ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: selectedGuards.isEmpty
                          ? null
                          : () => onShowSummary(selectedGuards),
                      borderRadius: AppRadius.sm.toBorderRadius,
                      child: Padding(
                        padding: AppSpacing.xs.yPadding,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.l10n.guardsSelectedCount(
                                selectedGuards.length,
                              ),
                              style: context.textTheme.labelMedium?.colour(
                                context.colors.onSurfaceVariant,
                              ),
                            ),
                            AppSpacing.xxs.h,
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  totalAmount.toUsd,
                                  style: context.textTheme.titleMedium
                                      ?.bold()
                                      .colour(context.colors.primary),
                                ),
                                if (selectedGuards.isNotEmpty) ...[
                                  AppSpacing.xs.w,
                                  Icon(
                                    Icons.keyboard_arrow_up_rounded,
                                    size: AppSizes.iconSm,
                                    color: context.colors.primary,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  AppSpacing.md.w,
                  SizedBox(
                    width: 38.wPercent(context),
                    child: AppButton(
                      text: context.l10n.book,
                      type: ButtonType.primary,
                      isLoading: isBooking,
                      onPressed: () => onShowSummary(selectedGuards),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PaymentSummaryCard extends StatelessWidget {
  const _PaymentSummaryCard({
    required this.period,
    required this.guards,
    required this.primaryRate,
    required this.operativeCost,
    required this.discountAmount,
    required this.plan,
    required this.taxPercent,
    required this.taxAmount,
    required this.totalAmount,
  });

  final BookingPeriod period;
  final List<BodyGuardModel> guards;
  final double primaryRate;
  final double operativeCost;
  final double discountAmount;

  /// The customer's active membership plan, if any.
  final MembershipPlanModel? plan;
  final double taxPercent;
  final double taxAmount;
  final double totalAmount;

  @override
  Widget build(BuildContext context) {
    return WrapperCard(
      padding: AppSpacing.lg.allPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.paymentSummary,
                style: context.textTheme.labelMedium
                    ?.copyWith(letterSpacing: 1.2)
                    .colour(context.colors.onSurfaceVariant),
              ),
              if (plan != null && plan!.name.isNotEmpty)
                QuickContainer(
                  px: AppSpacing.sm,
                  py: AppSpacing.xxs,
                  radius: AppRadius.xs,
                  color: context.colors.primary.withValues(alpha: 0.12),
                  border: Border.all(
                    color: context.colors.primary.withValues(alpha: 0.4),
                    width: 1.0,
                  ),
                  child: Text(
                    plan!.name.toUpperCase(),
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.primary,
                    ),
                  ),
                ),
            ],
          ),
          AppSpacing.smd.h,
          Divider(color: context.colors.outline, thickness: 0.4),
          AppSpacing.smd.h,
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        context.l10n.operativeRateSummary(
                          primaryRate.toUsd,
                          period.totalHours,
                        ),
                        style: context.textTheme.bodyMedium?.colour(
                          context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    BillingInfoButton(
                      period: period,
                      entries: [
                        for (final guard in guards)
                          (name: guard.name, rate: guard.hourlyRate),
                      ],
                    ),
                  ],
                ),
              ),
              Text(
                operativeCost.toUsd,
                style: context.textTheme.bodyMedium?.bold(),
              ),
            ],
          ),
          if (discountAmount > 0) ...[
            AppSpacing.md.h,
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.membershipDiscount,
                      style: context.textTheme.bodyMedium?.colour(
                        context.colors.success,
                      ),
                    ),
                    if (plan != null)
                      Text(
                        plan!.discountLabel(context.l10n),
                        style: context.textTheme.labelSmall?.colour(
                          context.colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                Text(
                  '-${discountAmount.toUsd}',
                  style: context.textTheme.bodyMedium?.bold().colour(
                    context.colors.success,
                  ),
                ),
              ],
            ),
          ],
          AppSpacing.md.h,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.taxSummary(taxPercent.toPercentageText),
                style: context.textTheme.bodyMedium?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
              Text(
                taxAmount.toUsd,
                style: context.textTheme.bodyMedium?.bold(),
              ),
            ],
          ),
          AppSpacing.smd.h,
          Divider(color: context.colors.outline, thickness: 0.4),
          AppSpacing.smd.h,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.totalAmount,
                    style: context.textTheme.labelLarge,
                  ),
                  AppSpacing.xxs.h,
                  Text(
                    context.l10n.includesAllTaxesInsurance,
                    style: context.textTheme.labelSmall?.regular().colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              Text(
                totalAmount.toUsd,
                style: context.textTheme.headlineSmall?.bold().colour(
                  context.colors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
