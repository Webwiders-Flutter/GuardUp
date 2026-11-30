import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '../../../../shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/state/api_state.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/booking/bloc/booked_slots/booked_slots_cubit.dart';
import '/features/booking/data/models/booking_slot.model.dart';
import '/features/booking/data/models/create_booking_request.model.dart';
import '/features/company/company.dart';
import '/features/settings/settings.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/widgets/booking/booking_location_field.widget.dart';
import '/shared/widgets/booking/booking_slot_draft.dart';
import '/shared/widgets/booking/booking_slot_selector.widget.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '/features/payments/presentation/screens/payment_success.screen.dart';
import '/core/extensions/localization.extension.dart';
import 'booking_confirmed.screen.dart';

/// Customer booking customization and confirmation screen.
///
/// Features:
/// - Transparent [AppAppBar] with right-aligned "Company Profile" title
/// - Executive [CompanyCard] summary
/// - 2x2 Date & Time selectors using [WrapperCard]
/// - Live search bar with luxury tune/filter squircle prefix icon
/// - Bodyguard operative roster cards with selection checkboxes using [BodyGuardCard]
/// - Payment summary card with tier badge, operative rates, discounts, and total
/// - Sticky bottom action button for reservation progression
class CompanyBookingScreen extends StatelessWidget {
  static const route = '/company-booking';

  final CompanyModel? company;
  final BodyGuardModel? initialBodyguard;

  const CompanyBookingScreen({super.key, this.company, this.initialBodyguard});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<BodyguardsBloc>(
            param1: BodyguardFilters(
              companyId: company?.id,
              ownership: BodyguardOwnership.companyManaged,
              statuses: const [UserStatus.active],
            ),
          )..add(const PaginationLoadRequested()),
        ),
        BlocProvider(
          create: (_) => sl<BookedSlotsCubit>()
            ..loadForDate(
              bodyguardIds: [
                if (initialBodyguard != null) initialBodyguard!.id,
              ],
              date: DateTime.now(),
            ),
        ),
      ],
      child: _CompanyBookingView(
        company: company,
        initialBodyguard: initialBodyguard,
      ),
    );
  }
}

class _CompanyBookingView extends StatefulWidget {
  final CompanyModel? company;
  final BodyGuardModel? initialBodyguard;

  const _CompanyBookingView({this.company, this.initialBodyguard});

  @override
  State<_CompanyBookingView> createState() => _CompanyBookingViewState();
}

class _CompanyBookingViewState extends State<_CompanyBookingView> {
  final _searchController = TextEditingController();
  final _addressController = TextEditingController();
  double? _selectedLatitude;
  double? _selectedLongitude;

  final ValueNotifier<List<BookingSlotDraft>> _slotsNotifier = ValueNotifier(
    [],
  );
  late final ValueNotifier<Set<String>> _selectedGuardIdsNotifier;
  final ValueNotifier<String> _searchQueryNotifier = ValueNotifier('');
  final ValueNotifier<DateTime> _activeDateNotifier = ValueNotifier(
    DateTime.now(),
  );

  Timer? _searchDebounce;
  late final PaginationController<BodyGuardModel> _paginationController;

  @override
  void initState() {
    super.initState();
    _selectedGuardIdsNotifier = ValueNotifier<Set<String>>({
      if (widget.initialBodyguard != null) widget.initialBodyguard!.id,
    });
    _selectedGuardIdsNotifier.addListener(_onSelectedGuardsChanged);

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
    _searchQueryNotifier.value = term.toLowerCase();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(AppDurations.slow, () {
      if (!mounted) return;
      context.read<BodyguardsBloc>().add(PaginationSearchChanged(term));
    });
  }

  void _onSelectedGuardsChanged() {
    if (!mounted) return;
    _slotsNotifier.value = const [];
    context.read<BookedSlotsCubit>().loadForDate(
      bodyguardIds: _selectedGuardIdsNotifier.value.toList(),
      date: _activeDateNotifier.value,
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _paginationController.dispose();
    _searchController.dispose();
    _addressController.dispose();
    _slotsNotifier.dispose();
    _selectedGuardIdsNotifier.removeListener(_onSelectedGuardsChanged);
    _selectedGuardIdsNotifier.dispose();
    _searchQueryNotifier.dispose();
    _activeDateNotifier.dispose();
    super.dispose();
  }

  // ── Calculation Helpers ────────────────────────────────────────────────────

  int get _calculatedHours =>
      _slotsNotifier.value.fold<int>(0, (sum, s) => sum + s.durationHours);

  void _handleNext() {
    final slots = _slotsNotifier.value;
    if (slots.isEmpty) {
      AppSnackbar.error(context.l10n.pleaseSelectAtLeastOneSlot);
      return;
    }
    if (_addressController.text.trim().isEmpty) {
      AppSnackbar.error(context.l10n.pleaseSelectBookingLocation);
      return;
    }

    final selectedIds = _selectedGuardIdsNotifier.value;
    final loadedGuards = _paginationController.value.items;
    final allKnownGuards = [
      if (widget.initialBodyguard != null) widget.initialBodyguard!,
      ...loadedGuards,
    ];
    final selectedGuards = allKnownGuards
        .where((g) => selectedIds.contains(g.id))
        .toList();
    if (selectedGuards.isEmpty) {
      AppSnackbar.error(context.l10n.pleaseSelectAtLeastOneBodyguard);
      return;
    }

    final customerId = context.read<AuthBloc>().state.user?.id ?? '';
    if (customerId.isEmpty) return;

    final settings = context.read<AdminSettingsCubit>().settings;
    final request = buildCreateBookingRequest(
      customerId: customerId,
      bodyguards: selectedGuards,
      companyId: widget.company?.id,
      slots: slots,
      taxPercent: settings.taxPercentage,
      platformCommissionPercent: settings.adminCommissionPercentage,
      address: _addressController.text,
      latitude: _selectedLatitude,
      longitude: _selectedLongitude,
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
          guardName: widget.company?.companyName ?? primaryGuard.name,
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

  @override
  Widget build(BuildContext context) {
    return BlocListener<BodyguardsBloc, BodyguardsState>(
      listenWhen: (previous, current) =>
          previous.pagination != current.pagination,
      listener: (context, state) =>
          _paginationController.updateState(state.pagination),
      child: Scaffold(
        appBar: AppAppBar.transparent(
          title: context.l10n.companyProfile,
          showBackIcon: true,
          alignTitle: AlignTitle.right,
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding:
                context.horizontalEdgeInsets +
                const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.md,
                ),
            child: AppButton(
              text: context.l10n.next,

              type: ButtonType.primary,
              trailing: Icon(
                Icons.arrow_forward_rounded,
                size: AppSizes.iconSm,
                color: context.colors.onPrimary,
              ),
              onPressed: _handleNext,
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ---------------------------------------------------------------
                // 1. Company Profile Header Card
                // ---------------------------------------------------------------
                if (widget.company != null) ...[
                  CompanyCard(
                    company: widget.company!,
                    onBookNow: () {
                      AppSnackbar.show(message: "Coming soon");
                      return;
                    },
                  ),
                  AppSpacing.xl.h,
                ],

                // ---------------------------------------------------------------
                // 2. Date & Time Slot Selection Section
                // ---------------------------------------------------------------
                BlocBuilder<BookedSlotsCubit, ApiState<List<BookingSlotModel>>>(
                  builder: (context, bookedState) {
                    return ListenableBuilder(
                      listenable: Listenable.merge([
                        _selectedGuardIdsNotifier,
                        _paginationController,
                      ]),
                      builder: (context, _) {
                        final selectedIds = _selectedGuardIdsNotifier.value;
                        final loadedGuards = _paginationController.value.items;
                        final allKnownGuards = [
                          if (widget.initialBodyguard != null)
                            widget.initialBodyguard!,
                          ...loadedGuards,
                        ];
                        final selectedGuardsList = allKnownGuards
                            .where((g) => selectedIds.contains(g.id))
                            .toList();
                        return BookingSlotSelector(
                          bodyguards: selectedGuardsList,
                          bookedSlots: bookedState.dataOrNull ?? const [],
                          slotsNotifier: _slotsNotifier,
                          onDateChanged: (date) {
                            _activeDateNotifier.value = date;
                            context.read<BookedSlotsCubit>().loadForDate(
                              bodyguardIds: _selectedGuardIdsNotifier.value
                                  .toList(),
                              date: date,
                            );
                          },
                        );
                      },
                    );
                  },
                ),
                AppSpacing.lg.h,

                // ---------------------------------------------------------------
                // 3. Booking Location Field
                // ---------------------------------------------------------------
                BookingLocationField(
                  controller: _addressController,
                  onLocationSelected: (_, lat, lng) {
                    _selectedLatitude = lat;
                    _selectedLongitude = lng;
                  },
                ),
                AppSpacing.lg.h,

                // ---------------------------------------------------------------
                // 3. Search Bar with Custom Filter Icon
                // ---------------------------------------------------------------
                AppTextField.search(
                  controller: _searchController,
                  size: AppInputSize.small,
                  decoration: InputDecoration(
                    hintText: context.l10n.searchBodyguardsNearYou,
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: context.colors.onSurfaceVariant,
                      size: AppSizes.iconSm + 2,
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
                AppSpacing.lg.h,

                // ---------------------------------------------------------------
                // 4. Selectable Bodyguards Operative List & 5. Payment Summary
                // ---------------------------------------------------------------
                AppPagination<BodyGuardModel>.list(
                  controller: _paginationController,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  enablePullToRefresh: false,
                  initialLoaderBuilder: (_) =>
                      const BodyGuardListSkeleton(itemCount: 3),
                  separatorBuilder: (context, index) => AppSpacing.md.h,
                  itemBuilder: (context, guard, index) {
                    return ListenableBuilder(
                      listenable: _selectedGuardIdsNotifier,
                      builder: (context, _) {
                        final isSelected = _selectedGuardIdsNotifier.value
                            .contains(guard.id);
                        return BodyGuardCard(
                          bodyguard: guard,
                          isSelected: isSelected,
                          onSelectedChanged: (selected) {
                            final updated = Set<String>.from(
                              _selectedGuardIdsNotifier.value,
                            );
                            if (selected == true) {
                              updated.add(guard.id);
                            } else {
                              updated.remove(guard.id);
                            }
                            _selectedGuardIdsNotifier.value = updated;
                          },
                          onTap: () {
                            final updated = Set<String>.from(
                              _selectedGuardIdsNotifier.value,
                            );
                            if (updated.contains(guard.id)) {
                              updated.remove(guard.id);
                            } else {
                              updated.add(guard.id);
                            }
                            _selectedGuardIdsNotifier.value = updated;
                          },
                        );
                      },
                    );
                  },
                  emptyBuilder: (context) => Padding(
                    padding: AppSpacing.lg.yPadding,
                    child: Center(
                      child: Text(
                        context.l10n.noActiveBodyguardsFound,
                        style: context.textTheme.bodyMedium?.colour(
                          context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                AppSpacing.md.h,

                ListenableBuilder(
                  listenable: Listenable.merge([
                    _selectedGuardIdsNotifier,
                    _paginationController,
                    _slotsNotifier,
                  ]),
                  builder: (context, _) {
                    final selectedIds = _selectedGuardIdsNotifier.value;
                    final loadedGuards = _paginationController.value.items;
                    final allKnownGuards = [
                      if (widget.initialBodyguard != null)
                        widget.initialBodyguard!,
                      ...loadedGuards,
                    ];
                    final selectedGuardsList = allKnownGuards
                        .where((g) => selectedIds.contains(g.id))
                        .toList();
                    final double primaryRate = selectedGuardsList.isNotEmpty
                        ? selectedGuardsList.fold<double>(
                            0.0,
                            (sum, g) => sum + g.hourlyRate,
                          )
                        : (widget.initialBodyguard?.hourlyRate ?? 60.0);
                    final int hours = _calculatedHours;
                    final double operativeCost = primaryRate * hours;
                    final double taxPercent = context
                        .select<AdminSettingsCubit, double>(
                          (c) => c.settings.taxPercentage,
                        );
                    final double taxAmount =
                        operativeCost * (taxPercent / 100.0);
                    final double totalAmount = operativeCost + taxAmount;

                    return _buildPaymentSummaryCard(
                      context: context,
                      primaryRate: primaryRate,
                      hours: hours,
                      operativeCost: operativeCost,
                      taxPercent: taxPercent,
                      taxAmount: taxAmount,
                      totalAmount: totalAmount,
                    );
                  },
                ),
                AppSpacing.xl.h,
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // SUBCOMPONENTS
  // ===========================================================================

  Widget _buildPaymentSummaryCard({
    required BuildContext context,
    required double primaryRate,
    required int hours,
    required double operativeCost,
    required double taxPercent,
    required double taxAmount,
    required double totalAmount,
  }) {
    return WrapperCard(
      padding: AppSpacing.lg.allPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: PAYMENT SUMMARY + EXECUTIVE TIER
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
                py: 3,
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

          // Line 1: Operative Rate ($60.00 x 4 hrs) -> $240.00
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Operative Rate (${primaryRate.toUsd} x $hours hrs)',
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
          AppSpacing.md.h,

          // Line 2: Tax
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Tax (${taxPercent.toPercentageText})',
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

          // Line 3: TOTAL AMOUNT -> $225.00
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
