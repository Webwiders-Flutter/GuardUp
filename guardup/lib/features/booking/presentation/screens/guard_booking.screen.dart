import '/core/extensions/availability.extension.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/extensions/number.extension.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/transaction.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/state/api_state.dart';
import '/core/extensions/membership_plan.extension.dart';
import '/features/payments/data/models/membership_plan.model.dart';
import '/core/extensions/user_membership.extension.dart';
import '/features/auth/bloc/auth_bloc.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '/features/booking/bloc/booking_period/booking_period_cubit.dart';
import '/features/booking/bloc/booking_action/booking_action_cubit.dart';
import '/features/booking/data/models/booking.model.dart';
import '/features/booking/data/models/booking_slot.model.dart';
import '/features/body_guard/data/models/user_availability.model.dart';
import '/core/utils/booking_hours.dart';
import '/features/booking/data/models/billing_window.model.dart';
import '/features/booking/data/models/booking_range.model.dart';
import '/features/booking/data/models/create_booking_request.model.dart';
import '/features/settings/settings.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/booking/booking_location_field.widget.dart';
import '/shared/widgets/booking/booking_range_picker.widget.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/state/app_state_view.dart';
import '/core/error/api_exception.dart';
import '../widgets/guard_booked_popup.dart';
import '../widgets/range_billing_sheet.widget.dart';
import '/features/payments/presentation/screens/payment_success.screen.dart';
import '/core/extensions/localization.extension.dart';

/// Guard booking: pick the start, the end and the location for one or more
/// guards and book. The whole stretch from start to end is booked; each guard
/// is charged for the hours their weekly availability covers in it, and
/// cannot be booked while a confirmed booking overlaps it. Pops `true` once
/// booked.
class GuardBookingScreen extends StatefulWidget {
  static const route = '/guard-booking';

  /// The guards to book together: one for an individual guard, several when
  /// picked from a company.
  final List<BodyGuardModel> bodyguards;

  const GuardBookingScreen({super.key, required this.bodyguards});

  @override
  State<GuardBookingScreen> createState() => _GuardBookingScreenState();
}

class _GuardBookingScreenState extends State<GuardBookingScreen> {
  final _rangeNotifier = ValueNotifier<BookingRange?>(null);
  // The guards being booked; the customer can drop any but the last.
  late final _guardsNotifier = ValueNotifier<List<BodyGuardModel>>(
    List.of(widget.bodyguards),
  );
  final _checkingNotifier = ValueNotifier<bool>(false);
  final _addressController = TextEditingController();
  double? _selectedLatitude;
  double? _selectedLongitude;

  @override
  void dispose() {
    _addressController.dispose();
    _rangeNotifier.dispose();
    _guardsNotifier.dispose();
    _checkingNotifier.dispose();
    super.dispose();
  }

  /// The hours each guard is charged for in [range].
  List<RangeBillingEntry> _billing(
    BuildContext context,
    BookingRange range,
    GuardAvailabilities availabilities,
  ) {
    final hours = context.read<AdminSettingsCubit>().settings;
    return [
      for (final guard in _guardsNotifier.value)
        (
          name: guard.name,
          rate: guard.hourlyRate,
          windows: BookingHours.of(
            range,
            (availabilities[guard.id] ?? const <UserAvailabilityModel>[])
                .withDefaultHours(hours.defaultStartHour, hours.defaultEndHour),
          ).billingWindows,
        ),
    ];
  }

  Future<void> _onNext(BuildContext context) async {
    final range = _rangeNotifier.value;
    if (range == null) {
      AppSnackbar.error(context.l10n.selectBookingRange);
      return;
    }
    // The picked time may have passed while the form was open.
    if (!range.start.isAfter(DateTime.now())) {
      AppSnackbar.error(context.l10n.periodStartInPast);
      return;
    }
    if (_addressController.text.trim().isEmpty) {
      AppSnackbar.error(context.l10n.pleaseSelectBookingLocation);
      return;
    }
    final availability = context.read<BookingPeriodCubit>();
    final days = availability.state.dataOrNull;
    final customerId = context.read<AuthBloc>().state.user?.id ?? '';
    if (days == null || customerId.isEmpty || _checkingNotifier.value) return;

    final guards = _guardsNotifier.value;

    _checkingNotifier.value = true;
    try {
      // Only confirmed bookings make a guard busy; availability only decides
      // the hours that are charged.
      final busy = await availability.busyBetween(
        bodyguardIds: [for (final guard in guards) guard.id],
        range: range,
      );
      if (!context.mounted) return;
      final booked = <String, List<BookingSlotModel>>{};
      for (final guard in guards) {
        final slots = busy.where((slot) => slot.bodyguardId == guard.id);
        if (slots.isNotEmpty) booked[guard.name] = slots.toList();
      }
      if (booked.isNotEmpty) {
        await showGuardBookedPopup(context, booked: booked);
        return;
      }

      final billing = _billing(context, range, days);
      final idle = billing.where((entry) => entry.windows.billedHours == 0);
      if (idle.isNotEmpty) {
        AppSnackbar.error(context.l10n.guardHasNoWorkingHours(idle.first.name));
        return;
      }

      final membership = context.read<AuthBloc>().state.activeMembership;
      final settings = context.read<AdminSettingsCubit>().settings;
      final subtotal = billing.fold<double>(
        0,
        (sum, entry) => sum + entry.rate * entry.windows.billedHours,
      );
      final request = buildCreateBookingRequestForRange(
        customerId: customerId,
        guards: [
          for (var i = 0; i < guards.length; i++)
            (guard: guards[i], windows: billing[i].windows),
        ],
        companyId: guards.first.companyId,
        range: range,
        discountAmount: membership.discountFor(subtotal),
        taxPercent: settings.taxPercentage,
        platformCommissionPercent: settings.adminCommissionPercentage,
        address: _addressController.text,
        latitude: _selectedLatitude,
        longitude: _selectedLongitude,
      );

      final cubit = context.read<BookingActionCubit>();
      await cubit.createBooking(request);
      final booking = cubit.state.dataOrNull;
      if (booking == null || !context.mounted) return;

      await context.push(
        PaymentSuccessScreen.route,
        extra: PaymentSuccessArgs(
          transaction: booking.paymentTransaction,
          user: context.read<AuthBloc>().state.user,
          buttonText: context.l10n.goBack,
        ),
      );
      // Booked: leave the form too.
      if (context.mounted) context.pop(true);
    } on ApiException catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context.apiErrorText(e, fallback: e.message));
      }
    } finally {
      if (mounted) _checkingNotifier.value = false;
    }
  }

  Widget _buildGuardCard(
    BuildContext context,
    BodyGuardModel guard, {
    VoidCallback? onRemove,
  }) {
    final photoUrl = guard.displayAvatar;
    final isNetworkPhoto = photoUrl.startsWith('http');
    return QuickContainer(
      w: double.infinity,
      px: 12,
      py: 15,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      color: context.colors.onPrimary,
      border: Border.all(
        color: context.colors.borderColor.withValues(alpha: 0.5),
        width: 1,
      ),
      child: Row(
        children: [
          Stack(
            alignment: AlignmentGeometry.bottomRight,
            children: [
              QuickContainer(
                mb: 5,
                mr: 5,
                borderColor: context.colors.primary.withValues(alpha: 0.6),
                borderWidth: 0.6,
                clipBehavior: .hardEdge,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: isNetworkPhoto
                      ? AppImage.network(
                          imageUrl: photoUrl,
                          fit: BoxFit.cover,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        )
                      : AppImage.asset(
                          assetPath: photoUrl.isNotEmpty
                              ? photoUrl
                              : Assets.images.profilePicture.path,
                          fit: BoxFit.cover,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                ),
              ),
              Positioned(
                child: Icon(
                  Icons.check_circle,
                  size: 18,
                  color: context.colors.primary,
                ),
              ),
            ],
          ),
          AppSpacing.sm.w,

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: .start,
              children: [
                Row(
                  mainAxisAlignment: .spaceBetween,
                  children: [
                    Row(
                      children: [
                        Text(
                          guard.name,
                          style: context.textTheme.titleSmall?.bold().colour(
                            context.colors.onSurface,
                          ),
                        ),
                        AppSpacing.xxs.w,
                        Assets.svg.verifiedShieldBadge.svg(
                          width: 14,
                          height: 14,
                        ),
                      ],
                    ),
                    // Rate in Primary
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: guard.hourlyRate.toUsd,
                            style: context.textTheme.titleSmall?.bold().colour(
                              context.colors.primary,
                            ),
                          ),
                          TextSpan(
                            text: context.l10n.perHourSlashSpaced,
                            style: context.textTheme.labelSmall
                                ?.copyWith(fontSize: 10)
                                .colour(context.colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                AppSpacing.xs.h,

                if (guard.specializationLine != null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          guard.specializationLine!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.textTheme.labelSmall
                              ?.copyWith(fontSize: 10)
                              .colour(context.colors.primary),
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.xs.h,
                ],

                Row(
                  children: [
                    Icon(
                      Icons.star_rounded,
                      size: 13,
                      color: context.colors.primary,
                    ),
                    AppSpacing.xxs.w,
                    Text(
                      guard.rating.toStringAsFixed(1),
                      style: context.textTheme.labelSmall
                          ?.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          )
                          .colour(context.colors.onSurface),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (onRemove != null) ...[
            AppSpacing.xs.w,
            InkResponse(
              onTap: onRemove,
              child: Icon(
                Icons.close_rounded,
                size: AppSizes.iconMd,
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final guardIds = [for (final guard in widget.bodyguards) guard.id];

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<BookingPeriodCubit>()..loadAvailabilities(guardIds),
        ),
        BlocProvider(create: (_) => sl<BookingActionCubit>()),
      ],
      child: Scaffold(
        backgroundColor: context.colors.transparent,
        appBar: AppAppBar.transparent(
          title: context.l10n.bookingDetails,
          fontSize: 14,
          showBackIcon: true,
          onBackTap: () => Navigator.of(context).pop(),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: context.horizontalEdgeInsets,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppSpacing.sm.h,

                      // 1. Mini Bodyguard Summary Card
                      ValueListenableBuilder<List<BodyGuardModel>>(
                        valueListenable: _guardsNotifier,
                        builder: (context, guards, _) => Column(
                          children: [
                            for (final guard in guards) ...[
                              _buildGuardCard(
                                context,
                                guard,
                                onRemove: guards.length > 1
                                    ? () => _guardsNotifier.value = [
                                        for (final g in guards)
                                          if (g.id != guard.id) g,
                                      ]
                                    : null,
                              ),
                              AppSpacing.sm.h,
                            ],
                          ],
                        ),
                      ),
                      AppSpacing.lg.h,

                      // 2. Booking period
                      BookingRangePicker(
                        rangeNotifier: _rangeNotifier,
                        minimumHours: context.select<AdminSettingsCubit, int>(
                          (c) => c.settings.minimumBookingHours,
                        ),
                        maxDays: context.select<AdminSettingsCubit, int>(
                          (c) => c.settings.maxBookingDays,
                        ),
                      ),
                      AppSpacing.lg.h,

                      // 3. Booking Location Field
                      BookingLocationField(
                        controller: _addressController,
                        onLocationSelected: (_, lat, lng) {
                          _selectedLatitude = lat;
                          _selectedLongitude = lng;
                        },
                      ),
                      AppSpacing.lg.h,

                      // 4. PAYMENT SUMMARY Section
                      BlocBuilder<
                        BookingPeriodCubit,
                        ApiState<GuardAvailabilities>
                      >(
                        builder: (context, availability) => ListenableBuilder(
                          listenable: Listenable.merge([
                            _rangeNotifier,
                            _guardsNotifier,
                          ]),
                          builder: (context, _) {
                            final range = _rangeNotifier.value;
                            if (availability.isFailure) {
                              return AppStateView.error(
                                message: context.apiErrorText(
                                  availability.errorOrNull,
                                  fallback: availability.errorMessageOrNull,
                                ),
                                onAction: () => context
                                    .read<BookingPeriodCubit>()
                                    .loadAvailabilities(guardIds),
                              );
                            }
                            // Hours differ per guard: only the time inside a
                            // guard's weekly availability is charged.
                            final availabilities = availability.dataOrNull;
                            final billing =
                                range == null || availabilities == null
                                ? const <RangeBillingEntry>[]
                                : _billing(context, range, availabilities);
                            final durationHours = billing.fold<int>(
                              0,
                              (sum, entry) => sum + entry.windows.billedHours,
                            );
                            final operativeSubtotal = billing.fold<double>(
                              0,
                              (sum, entry) =>
                                  sum + entry.rate * entry.windows.billedHours,
                            );
                            final taxPercent = context
                                .select<AdminSettingsCubit, double>(
                                  (c) => c.settings.taxPercentage,
                                );
                            final discountAmount = context
                                .select<AuthBloc, double>(
                                  (b) => b.state.activeMembership.discountFor(
                                    operativeSubtotal,
                                  ),
                                );
                            final plan = context
                                .select<AuthBloc, MembershipPlanModel?>(
                                  (b) => b.state.activeMembership?.planSnapshot,
                                );
                            final planName = plan?.name;
                            final taxableAmount =
                                operativeSubtotal - discountAmount;
                            final taxAmount =
                                taxableAmount * (taxPercent / 100.0);
                            final finalTotal = taxableAmount + taxAmount;

                            return QuickContainer(
                              w: double.infinity,
                              p: AppSpacing.md,
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                              color: context.colors.onPrimary,
                              border: Border.all(
                                color: context.colors.borderColor.withValues(
                                  alpha: 0.5,
                                ),
                                width: 1,
                              ),
                              child: Column(
                                crossAxisAlignment: .start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        context.l10n.paymentSummary,
                                        style: context.textTheme.labelMedium
                                            ?.bold()
                                            .copyWith(letterSpacing: 0.8)
                                            .colour(
                                              context.colors.onSurfaceVariant,
                                            ),
                                      ),
                                      if (planName != null &&
                                          planName.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: AppSpacing.sm,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: context.colors.primary
                                                .withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            border: Border.all(
                                              color: context.colors.primary
                                                  .withValues(alpha: 0.5),
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Text(
                                            planName.toUpperCase(),
                                            style: context.textTheme.labelSmall
                                                ?.copyWith(
                                                  fontSize: 9.5,
                                                  letterSpacing: 0.5,
                                                )
                                                .colour(context.colors.primary),
                                          ),
                                        ),
                                    ],
                                  ),

                                  Divider(
                                    color: context.colors.outlineVariant
                                        .withValues(alpha: 0.4),
                                    height: 25,
                                  ),

                                  Row(
                                    children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                context.l10n.operativeCostHours(
                                                  durationHours,
                                                ),
                                                style: context
                                                    .textTheme
                                                    .bodySmall
                                                    ?.colour(
                                                      context
                                                          .colors
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ),
                                            if (range != null &&
                                                billing.isNotEmpty)
                                              RangeBillingInfoButton(
                                                start: range.start,
                                                end: range.end,
                                                entries: billing,
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        operativeSubtotal.toUsd,
                                        style: context.textTheme.bodySmall
                                            ?.colour(context.colors.onSurface),
                                      ),
                                    ],
                                  ),
                                  AppSpacing.sm.h,

                                  if (discountAmount > 0) ...[
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              context.l10n.membershipDiscount,
                                              style: context.textTheme.bodySmall
                                                  ?.colour(
                                                    context.colors.success,
                                                  ),
                                            ),
                                            if (plan != null)
                                              Text(
                                                plan.discountLabel(
                                                  context.l10n,
                                                ),
                                                style: context
                                                    .textTheme
                                                    .labelSmall
                                                    ?.colour(
                                                      context
                                                          .colors
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                          ],
                                        ),
                                        Text(
                                          '-${discountAmount.toUsd}',
                                          style: context.textTheme.bodySmall
                                              ?.colour(context.colors.success),
                                        ),
                                      ],
                                    ),
                                    AppSpacing.sm.h,
                                  ],

                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        context.l10n.taxSummary(
                                          '${taxPercent.toStringAsFixed(taxPercent % 1 == 0 ? 0 : 1)}%',
                                        ),
                                        style: context.textTheme.bodySmall
                                            ?.colour(
                                              context.colors.onSurfaceVariant,
                                            ),
                                      ),
                                      Text(
                                        taxAmount.toUsd,
                                        style: context.textTheme.bodySmall
                                            ?.colour(context.colors.onSurface),
                                      ),
                                    ],
                                  ),
                                  Divider(
                                    color: context.colors.outlineVariant
                                        .withValues(alpha: 0.4),
                                    height: 25,
                                  ),

                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        context.l10n.totalAmount,
                                        style: context.textTheme.labelMedium
                                            ?.bold()
                                            .colour(context.colors.onSurface),
                                      ),
                                      Text(
                                        finalTotal.toUsd,
                                        style: context.textTheme.titleLarge
                                            ?.bold()
                                            .colour(context.colors.primary),
                                      ),
                                    ],
                                  ),
                                  // AppSpacing.xxs.h,

                                  Text(
                                    context.l10n.includesAllTaxesInsurance,
                                    style: context.textTheme.labelSmall
                                        ?.copyWith(fontSize: 10)
                                        .colour(
                                          context.colors.onSurfaceVariant
                                              .withValues(alpha: 0.6),
                                        ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),

                      AppSpacing.xl.h,
                    ],
                  ),
                ),
              ),

              // Bottom Pinned Next Button
              Padding(
                padding: context.horizontalEdgeInsets.add(
                  const EdgeInsets.only(bottom: AppSpacing.lg),
                ),
                child: BlocConsumer<BookingActionCubit, ApiState<BookingModel>>(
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
                  builder: (context, state) => ValueListenableBuilder<bool>(
                    valueListenable: _checkingNotifier,
                    builder: (context, isChecking, _) => AppButton(
                      text: context.l10n.next,
                      isLoading: isChecking || state.isLoading,
                      height: AppSizes.buttonMd,
                      size: ButtonSize.large,
                      trailing: Icon(
                        Icons.arrow_forward_rounded,
                        size: AppSizes.iconSm,
                        color: context.colors.onPrimary,
                      ),
                      onPressed: () => _onNext(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
