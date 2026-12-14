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
import '/features/auth/bloc/auth_bloc.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '/features/booking/bloc/booking_period/booking_period_cubit.dart';
import '/features/booking/bloc/booking_action/booking_action_cubit.dart';
import '/features/booking/data/models/booking.model.dart';
import '/features/body_guard/data/models/user_availability.model.dart';
import '/features/booking/data/models/booking_period.model.dart';
import '/core/utils/booking_coverage.dart';
import '/features/booking/data/models/create_booking_request.model.dart';
import '/features/settings/settings.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/booking/booking_location_field.widget.dart';
import '/shared/widgets/booking/booking_period_picker.widget.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/state/app_state_view.dart';
import '/core/error/api_exception.dart';
import '../widgets/billing_breakdown_sheet.widget.dart';
import '../widgets/guard_busy_popup.dart';
import '/features/payments/presentation/screens/payment_success.screen.dart';
import '/core/extensions/localization.extension.dart';

/// Guard booking: pick the dates, daily hours and location for one guard, check
/// that the guard can work every day and book.
class GuardBookingScreen extends StatefulWidget {
  static const route = '/guard-booking';

  final BodyGuardModel bodyguard;

  const GuardBookingScreen({super.key, required this.bodyguard});

  @override
  State<GuardBookingScreen> createState() => _GuardBookingScreenState();
}

class _GuardBookingScreenState extends State<GuardBookingScreen> {
  final _periodNotifier = ValueNotifier<BookingPeriod?>(null);
  final _checkingNotifier = ValueNotifier<bool>(false);
  final _addressController = TextEditingController();
  double? _selectedLatitude;
  double? _selectedLongitude;

  @override
  void dispose() {
    _addressController.dispose();
    _periodNotifier.dispose();
    _checkingNotifier.dispose();
    super.dispose();
  }

  Future<void> _onNext(BuildContext context) async {
    final period = _periodNotifier.value;
    if (period == null) {
      AppSnackbar.error(context.l10n.selectBookingPeriod);
      return;
    }
    // The picked time may have passed while the form was open.
    if (!period.shifts.first.start.isAfter(DateTime.now())) {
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

    final guard = widget.bodyguard;

    _checkingNotifier.value = true;
    try {
      final busy = await availability.busyPeriods(
        bodyguardIds: [guard.id],
        period: period,
      );
      if (!context.mounted) return;
      final hours = context.read<AdminSettingsCubit>().settings;
      final problems = BookingCoverage.problems(
        period: period,
        availabilities: days.withDefaultHours(
          hours.defaultStartHour,
          hours.defaultEndHour,
        ),
        busy: busy.where((slot) => slot.bodyguardId == guard.id),
      );
      if (problems.isNotEmpty) {
        await showGuardBusyPopup(
          context,
          period: period,
          problems: {guard.name: problems},
        );
        return;
      }

      final settings = context.read<AdminSettingsCubit>().settings;
      final request = buildCreateBookingRequest(
        customerId: customerId,
        bodyguards: [guard],
        companyId: guard.companyId,
        period: period,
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
      if (context.mounted) context.pop();
    } on ApiException catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context.apiErrorText(e, fallback: e.message));
      }
    } finally {
      if (mounted) _checkingNotifier.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final guardName = widget.bodyguard.name;
    final photoPath =
        widget.bodyguard.profileImageUrl ??
        Assets.images.onboardingImage01.path;
    final hourlyRate = widget.bodyguard.hourlyRate;

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              sl<BookingPeriodCubit>()..loadAvailability(widget.bodyguard.id),
        ),
        BlocProvider(create: (_) => sl<BookingActionCubit>()),
      ],
      child: Scaffold(
        backgroundColor: context.colors.transparent,
        appBar: AppAppBar.transparent(
          title: context.l10n.bookingDetails,
          fontSize: 14,
          showBackIcon: true,
          alignTitle: AlignTitle.right,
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
                      QuickContainer(
                        w: double.infinity,
                        px: 12,
                        py: 15,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        color: context.colors.onPrimary,
                        border: Border.all(
                          color: context.colors.borderColor.withValues(
                            alpha: 0.5,
                          ),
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
                                  borderColor: context.colors.primary
                                      .withValues(alpha: 0.6),
                                  borderWidth: 0.6,
                                  clipBehavior: .hardEdge,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                  child: SizedBox(
                                    width: 52,
                                    height: 52,
                                    child: AppImage.asset(
                                      assetPath: photoPath,
                                      fit: BoxFit.cover,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.md,
                                      ),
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
                                            guardName,
                                            style: context.textTheme.titleSmall
                                                ?.bold()
                                                .colour(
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
                                              text: hourlyRate.toUsd,
                                              style: context
                                                  .textTheme
                                                  .titleSmall
                                                  ?.bold()
                                                  .colour(
                                                    context.colors.primary,
                                                  ),
                                            ),
                                            TextSpan(
                                              text: context
                                                  .l10n
                                                  .perHourSlashSpaced,
                                              style: context
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(fontSize: 10)
                                                  .colour(
                                                    context
                                                        .colors
                                                        .onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  AppSpacing.xs.h,

                                  Row(
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: context.colors.success,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      AppSpacing.sm.w,
                                      Text(
                                        context
                                            .l10n
                                            .licensedArmedCorporateVisits,
                                        style: context.textTheme.labelSmall
                                            ?.copyWith(fontSize: 10)
                                            .colour(context.colors.primary),
                                      ),
                                    ],
                                  ),
                                  AppSpacing.xs.h,

                                  Row(
                                    children: [
                                      Icon(
                                        Icons.star_rounded,
                                        size: 13,
                                        color: context.colors.primary,
                                      ),
                                      AppSpacing.xxs.w,
                                      Text(
                                        widget.bodyguard.rating.toStringAsFixed(
                                          1,
                                        ),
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
                          ],
                        ),
                      ),
                      AppSpacing.lg.h,

                      // 2. Booking period
                      BookingPeriodPicker(
                        periodNotifier: _periodNotifier,
                        minimumHours: context.select<AdminSettingsCubit, int>(
                          (c) => c.settings.minimumBookingHours,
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
                        ApiState<List<UserAvailabilityModel>>
                      >(
                        builder: (context, availability) =>
                            ValueListenableBuilder<BookingPeriod?>(
                              valueListenable: _periodNotifier,
                              builder: (context, period, _) {
                                if (availability.isFailure) {
                                  return AppStateView.error(
                                    message: context.apiErrorText(
                                      availability.errorOrNull,
                                      fallback: availability.errorMessageOrNull,
                                    ),
                                    onAction: () => context
                                        .read<BookingPeriodCubit>()
                                        .loadAvailability(widget.bodyguard.id),
                                  );
                                }
                                final durationHours = period?.totalHours ?? 0;
                                final operativeSubtotal =
                                    hourlyRate * durationHours;
                                final taxPercent = context
                                    .select<AdminSettingsCubit, double>(
                                      (c) => c.settings.taxPercentage,
                                    );
                                final taxAmount =
                                    operativeSubtotal * (taxPercent / 100.0);
                                final finalTotal =
                                    operativeSubtotal + taxAmount;

                                return QuickContainer(
                                  w: double.infinity,
                                  p: AppSpacing.md,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.lg,
                                  ),
                                  color: context.colors.onPrimary,
                                  border: Border.all(
                                    color: context.colors.borderColor
                                        .withValues(alpha: 0.5),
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
                                                  context
                                                      .colors
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: AppSpacing.sm,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: context.colors.primary
                                                  .withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              border: Border.all(
                                                color: context.colors.primary
                                                    .withValues(alpha: 0.5),
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Text(
                                              context.l10n.executiveTier,
                                              style: context
                                                  .textTheme
                                                  .labelSmall
                                                  ?.copyWith(
                                                    fontSize: 9.5,
                                                    letterSpacing: 0.5,
                                                  )
                                                  .colour(
                                                    context.colors.primary,
                                                  ),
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
                                                    context.l10n
                                                        .operativeRateSummary(
                                                          hourlyRate.toUsd,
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
                                                if (period != null)
                                                  BillingInfoButton(
                                                    period: period,
                                                    entries: [
                                                      (
                                                        name: guardName,
                                                        rate: hourlyRate,
                                                      ),
                                                    ],
                                                  ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            operativeSubtotal.toUsd,
                                            style: context.textTheme.bodySmall
                                                ?.colour(
                                                  context.colors.onSurface,
                                                ),
                                          ),
                                        ],
                                      ),
                                      AppSpacing.sm.h,

                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Tax (${taxPercent.toStringAsFixed(taxPercent % 1 == 0 ? 0 : 1)}%)',
                                            style: context.textTheme.bodySmall
                                                ?.colour(
                                                  context
                                                      .colors
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                          Text(
                                            taxAmount.toUsd,
                                            style: context.textTheme.bodySmall
                                                ?.colour(
                                                  context.colors.onSurface,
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
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            context.l10n.totalAmount,
                                            style: context.textTheme.labelMedium
                                                ?.bold()
                                                .colour(
                                                  context.colors.onSurface,
                                                ),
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
