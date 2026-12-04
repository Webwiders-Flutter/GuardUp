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
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/booking/data/models/create_booking_request.model.dart';
import '/features/company/company.dart';
import '/features/customer/presentation/screens/search_bodyguards.screen.dart';
import '/features/payments/presentation/screens/payment_success.screen.dart';
import '/features/settings/settings.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/models/geo_point.model.dart';
import '/shared/widgets/booking/booking_slot_draft.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_sheet.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '/shared/widgets/state/app_state_view.dart';
import 'booking_confirmed.screen.dart';

/// Typed route arguments for [CompanyGuardSelectionScreen].
class CompanyGuardSelectionArgs {
  const CompanyGuardSelectionArgs({
    this.company,
    required this.slots,
    required this.address,
    this.latitude,
    this.longitude,
    this.initialBodyguard,
  });

  final CompanyModel? company;
  final List<BookingSlotDraft> slots;
  final String address;
  final double? latitude;
  final double? longitude;
  final BodyGuardModel? initialBodyguard;
}

/// Step 2 of company booking: pick one or more guards free for every selected
/// slot and confirm the booking.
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

    return BlocProvider(
      create: (_) => sl<BodyguardsBloc>(
        param1: BodyguardFilters(
          companyId: companyId,
          ownership: BodyguardOwnership.companyManaged,
          statuses: const [UserStatus.active],
          excludeExpiredDocuments: true,
          slots: args.slots.map((s) => s.toWindow()).toList(),
        ).withArea(bookingArea),
      )..add(const PaginationLoadRequested()),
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

  int get _totalHours =>
      widget.args.slots.fold<int>(0, (sum, s) => sum + s.durationHours);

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

  void _handleBook(List<BodyGuardModel> selectedGuards) {
    if (selectedGuards.isEmpty) {
      AppSnackbar.error(context.l10n.pleaseSelectAtLeastOneBodyguard);
      return;
    }

    final customerId = context.read<AuthBloc>().state.user?.id ?? '';
    if (customerId.isEmpty) return;

    final settings = context.read<AdminSettingsCubit>().settings;
    final slots = widget.args.slots;
    final request = buildCreateBookingRequest(
      customerId: customerId,
      bodyguards: selectedGuards,
      companyId:
          widget.args.company?.id ?? widget.args.initialBodyguard?.companyId,
      slots: slots,
      taxPercent: settings.taxPercentage,
      platformCommissionPercent: settings.adminCommissionPercentage,
      address: widget.args.address,
      latitude: widget.args.latitude,
      longitude: widget.args.longitude,
    );

    final primaryGuard = selectedGuards.first;
    final firstSlot = slots.first;

    context.push(
      PaymentSuccessScreen.route,
      extra: PaymentSuccessArgs(
        buttonText: context.l10n.next,
        nextRoute: BookingConfirmedScreen.route,
        pushNext: true,
        bookingRequest: request,
        nextExtra: BookingConfirmedArgs(
          bodyguard: primaryGuard,
          guardName: widget.args.company?.companyName ?? primaryGuard.name,
          guardPhoto: primaryGuard.profileImageUrl,
          startDate: firstSlot.date,
          startTime: firstSlot.startTime,
          endDate: firstSlot.date,
          endTime: firstSlot.endTime,
          hourlyRate: primaryGuard.hourlyRate,
        ),
      ),
    );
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
    final hours = _totalHours;
    final operativeCost = primaryRate * hours;
    final settings = context.read<AdminSettingsCubit>().settings;
    final taxPercent = settings.taxPercentage;
    final commissionPercent = settings.adminCommissionPercentage;
    final commissionAmount = operativeCost * (commissionPercent / 100.0);
    final taxAmount = (operativeCost + commissionAmount) * (taxPercent / 100.0);
    final totalAmount = operativeCost + commissionAmount + taxAmount;

    AppSheet.show<void>(
      context: context,
      title: context.l10n.paymentSummary,
      action: AppSheetHeaderAction.close,
      child: _PaymentSummaryCard(
        primaryRate: primaryRate,
        hours: hours,
        operativeCost: operativeCost,
        taxPercent: taxPercent,
        taxAmount: taxAmount,
        commissionPercent: commissionPercent,
        commissionAmount: commissionAmount,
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
    return BlocListener<BodyguardsBloc, BodyguardsState>(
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
          alignTitle: AlignTitle.right,
        ),
        bottomNavigationBar: _StickyBookingBar(
          selectedGuardsNotifier: _selectedGuardsNotifier,
          totalHours: _totalHours,
          onShowSummary: _showPaymentSummarySheet,
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: context.horizontalEdgeInsets + AppSpacing.sm.tPadding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SlotSummaryCard(
                      slots: widget.args.slots,
                      totalHours: _totalHours,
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
                                    context.l10n.guardUnavailableForSlots(name),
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
                                                  slots: currentFilters.slots,
                                                  ownership:
                                                      currentFilters.ownership,
                                                  companyId:
                                                      currentFilters.companyId,
                                                  availability: currentFilters
                                                      .availability,
                                                )
                                                .withArea(currentFilters.area),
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
                                      color: context.colors.primary.withValues(
                                        alpha: 0.35,
                                      ),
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
                    message: context.l10n.noGuardsAvailableForSlots,
                    subtitle: context.l10n.noGuardsAvailableForSlotsHint,
                    actionText: context.l10n.editSlots,
                    onAction: () => context.pop(),
                  ),
                  itemBuilder: (context, guard, index) {
                    return ValueListenableBuilder<Map<String, BodyGuardModel>>(
                      valueListenable: _selectedGuardsNotifier,
                      builder: (context, selectedMap, _) {
                        return BodyGuardCard(
                          bodyguard: guard,
                          availabilityStatus: guard.availabilityForSlots(
                            widget.args.slots,
                          ),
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
    );
  }
}

class _SlotSummaryCard extends StatelessWidget {
  const _SlotSummaryCard({
    required this.slots,
    required this.totalHours,
    required this.onEdit,
  });

  final List<BookingSlotDraft> slots;
  final int totalHours;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final uniqueDates = <String>[];
    for (final slot in slots) {
      final label = slot.date.shortDayMonth;
      if (!uniqueDates.contains(label)) {
        uniqueDates.add(label);
      }
    }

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
                  context.l10n.slotSummary(slots.length, totalHours),
                  style: context.textTheme.titleSmall?.semiBold().colour(
                    context.colors.onSurface,
                  ),
                ),
                if (uniqueDates.isNotEmpty) ...[
                  AppSpacing.xxs.h,
                  Text(
                    uniqueDates.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                ],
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
    required this.totalHours,
    required this.onShowSummary,
  });

  final ValueNotifier<Map<String, BodyGuardModel>> selectedGuardsNotifier;
  final int totalHours;
  final ValueChanged<List<BodyGuardModel>> onShowSummary;

  @override
  Widget build(BuildContext context) {
    final settings = context
        .select<AdminSettingsCubit, ({double tax, double commission})>(
          (c) => (
            tax: c.settings.taxPercentage,
            commission: c.settings.adminCommissionPercentage,
          ),
        );

    return ValueListenableBuilder<Map<String, BodyGuardModel>>(
      valueListenable: selectedGuardsNotifier,
      builder: (context, selectedMap, _) {
        final selectedGuards = selectedMap.values.toList();
        final primaryRate = selectedGuards.fold<double>(
          0.0,
          (sum, g) => sum + g.hourlyRate,
        );
        final operativeCost = primaryRate * totalHours;
        final commissionAmount = operativeCost * (settings.commission / 100.0);
        final taxAmount =
            (operativeCost + commissionAmount) * (settings.tax / 100.0);
        final totalAmount = operativeCost + commissionAmount + taxAmount;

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
    required this.primaryRate,
    required this.hours,
    required this.operativeCost,
    required this.taxPercent,
    required this.taxAmount,
    required this.commissionPercent,
    required this.commissionAmount,
    required this.totalAmount,
  });

  final double primaryRate;
  final int hours;
  final double operativeCost;
  final double taxPercent;
  final double taxAmount;
  final double commissionPercent;
  final double commissionAmount;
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
                  context.l10n.executiveTier,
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.operativeRateSummary(primaryRate.toUsd, hours),
                style: context.textTheme.bodyMedium?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
              Text(
                operativeCost.toUsd,
                style: context.textTheme.bodyMedium?.bold(),
              ),
            ],
          ),
          if (commissionAmount > 0) ...[
            AppSpacing.md.h,
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Platform Commission (${commissionPercent.toPercentageText})',
                  style: context.textTheme.bodyMedium?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  commissionAmount.toUsd,
                  style: context.textTheme.bodyMedium?.bold(),
                ),
              ],
            ),
            AppSpacing.md.h,
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Subtotal',
                  style: context.textTheme.bodyMedium?.semiBold().colour(
                    context.colors.onSurface,
                  ),
                ),
                Text(
                  (operativeCost + commissionAmount).toUsd,
                  style: context.textTheme.bodyMedium?.bold(),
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
