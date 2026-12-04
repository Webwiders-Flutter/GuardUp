import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/state/api_state.dart';
import '/features/auth/bloc/auth_bloc.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '/features/booking/bloc/booked_slots/booked_slots_cubit.dart';
import '/features/booking/data/models/booking_slot.model.dart';
import '/features/booking/data/models/create_booking_request.model.dart';
import '/features/settings/settings.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/booking/booking_location_field.widget.dart';
import '/shared/widgets/booking/booking_slot_draft.dart';
import '/shared/widgets/booking/booking_slot_selector.widget.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/app_image.dart';
import '/features/payments/presentation/screens/payment_success.screen.dart';
import '/core/extensions/localization.extension.dart';
import 'booking_confirmed.screen.dart';

/// Screen 4: Final Booking Details & Payment Summary review screen before payment authorization.
class GuardBookingScreen extends StatefulWidget {
  static const route = '/guard-booking';

  final BodyGuardModel? bodyguard;
  final DateTime startDate;
  final TimeOfDay startTime;
  final DateTime endDate;
  final TimeOfDay endTime;
  final int durationHours;
  final double hourlyRate;
  final List<BookingSlotDraft>? initialSlots;

  const GuardBookingScreen({
    super.key,
    this.bodyguard,
    required this.startDate,
    required this.startTime,
    required this.endDate,
    required this.endTime,
    this.durationHours = 4,
    this.hourlyRate = 60.0,
    this.initialSlots,
  });

  @override
  State<GuardBookingScreen> createState() => _GuardBookingScreenState();
}

class _GuardBookingScreenState extends State<GuardBookingScreen> {
  late final ValueNotifier<List<BookingSlotDraft>> _slotsNotifier;
  final _addressController = TextEditingController();
  double? _selectedLatitude;
  double? _selectedLongitude;

  @override
  void initState() {
    super.initState();
    _slotsNotifier = ValueNotifier<List<BookingSlotDraft>>(
      widget.initialSlots ?? const [],
    );
  }

  @override
  void dispose() {
    _addressController.dispose();
    _slotsNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final guardName = widget.bodyguard?.name ?? 'Vikram Singh';
    final photoPath =
        widget.bodyguard?.profileImageUrl ??
        Assets.images.onboardingImage01.path;
    final hourlyRate = widget.hourlyRate;

    return BlocProvider(
      create: (_) => sl<BookedSlotsCubit>()
        ..loadForDate(
          bodyguardIds: [if (widget.bodyguard != null) widget.bodyguard!.id],
          date: widget.startDate,
        ),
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
                                              text: '\$${hourlyRate.toInt()}',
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
                                        (widget.bodyguard?.rating ?? 0.0)
                                            .toStringAsFixed(1),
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

                      // 2. Multi-date & Multi-slot Selector
                      BlocBuilder<
                        BookedSlotsCubit,
                        ApiState<List<BookingSlotModel>>
                      >(
                        builder: (context, bookedState) {
                          return BookingSlotSelector(
                            bodyguards: [
                              if (widget.bodyguard != null) widget.bodyguard!,
                            ],
                            bookedSlots: bookedState.dataOrNull ?? const [],
                            slotsNotifier: _slotsNotifier,
                            onDateChanged: (date) =>
                                context.read<BookedSlotsCubit>().loadForDate(
                                  bodyguardIds: [
                                    if (widget.bodyguard != null)
                                      widget.bodyguard!.id,
                                  ],
                                  date: date,
                                ),
                          );
                        },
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

                      // 3. PAYMENT SUMMARY Section
                      ValueListenableBuilder<List<BookingSlotDraft>>(
                        valueListenable: _slotsNotifier,
                        builder: (context, slots, _) {
                          final durationHours = slots.fold<int>(
                            0,
                            (sum, s) => sum + s.durationHours,
                          );
                          final operativeSubtotal = hourlyRate * durationHours;
                          final taxPercent = context
                              .select<AdminSettingsCubit, double>(
                                (c) => c.settings.taxPercentage,
                              );
                          final commissionPercent = context
                              .select<AdminSettingsCubit, double>(
                                (c) => c.settings.adminCommissionPercentage,
                              );
                          final commissionAmount =
                              operativeSubtotal * (commissionPercent / 100.0);
                          final taxAmount =
                              (operativeSubtotal + commissionAmount) *
                              (taxPercent / 100.0);
                          final finalTotal =
                              operativeSubtotal + commissionAmount + taxAmount;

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
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: context.colors.primary
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: context.colors.primary
                                              .withValues(alpha: 0.5),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Text(
                                        context.l10n.executiveTier,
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
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Operative Rate (\$${hourlyRate.toStringAsFixed(2)} x $durationHours hrs)',
                                      style: context.textTheme.bodySmall
                                          ?.colour(
                                            context.colors.onSurfaceVariant,
                                          ),
                                    ),
                                    Text(
                                      '\$${operativeSubtotal.toStringAsFixed(2)}',
                                      style: context.textTheme.bodySmall
                                          ?.colour(context.colors.onSurface),
                                    ),
                                  ],
                                ),
                                if (commissionAmount > 0) ...[
                                  AppSpacing.sm.h,
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Platform Commission (${commissionPercent.toStringAsFixed(commissionPercent % 1 == 0 ? 0 : 1)}%)',
                                        style: context.textTheme.bodySmall
                                            ?.colour(
                                              context.colors.onSurfaceVariant,
                                            ),
                                      ),
                                      Text(
                                        '\$${commissionAmount.toStringAsFixed(2)}',
                                        style: context.textTheme.bodySmall
                                            ?.colour(context.colors.onSurface),
                                      ),
                                    ],
                                  ),
                                  AppSpacing.sm.h,
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Subtotal',
                                        style: context.textTheme.bodySmall
                                            ?.semiBold()
                                            .colour(context.colors.onSurface),
                                      ),
                                      Text(
                                        '\$${(operativeSubtotal + commissionAmount).toStringAsFixed(2)}',
                                        style: context.textTheme.bodySmall
                                            ?.semiBold()
                                            .colour(context.colors.onSurface),
                                      ),
                                    ],
                                  ),
                                ],
                                AppSpacing.sm.h,

                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Tax (${taxPercent.toStringAsFixed(taxPercent % 1 == 0 ? 0 : 1)}%)',
                                      style: context.textTheme.bodySmall
                                          ?.colour(
                                            context.colors.onSurfaceVariant,
                                          ),
                                    ),
                                    Text(
                                      '\$${taxAmount.toStringAsFixed(2)}',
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
                                      '\$${finalTotal.toStringAsFixed(2)}',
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
                child: AppButton(
                  text: context.l10n.next,
                  height: 48,
                  size: ButtonSize.large,
                  trailing: Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: context.colors.onPrimary,
                  ),
                  onPressed: () {
                    final slots = _slotsNotifier.value;
                    if (slots.isEmpty) {
                      AppSnackbar.error(
                        context.l10n.pleaseSelectAtLeastOneSlot,
                      );
                      return;
                    }
                    if (_addressController.text.trim().isEmpty) {
                      AppSnackbar.error(
                        context.l10n.pleaseSelectBookingLocation,
                      );
                      return;
                    }
                    final guard = widget.bodyguard;
                    final customerId =
                        context.read<AuthBloc>().state.user?.id ?? '';
                    if (guard == null || customerId.isEmpty) return;

                    final settings = context
                        .read<AdminSettingsCubit>()
                        .settings;
                    final request = buildCreateBookingRequest(
                      customerId: customerId,
                      bodyguards: [guard],
                      companyId: guard.companyId,
                      slots: slots,
                      taxPercent: settings.taxPercentage,
                      platformCommissionPercent:
                          settings.adminCommissionPercentage,
                      address: _addressController.text,
                      latitude: _selectedLatitude,
                      longitude: _selectedLongitude,
                    );

                    final firstSlot = slots.first;
                    context.push(
                      PaymentSuccessScreen.route,
                      extra: PaymentSuccessArgs(
                        buttonText: context.l10n.next,
                        nextRoute: BookingConfirmedScreen.route,
                        pushNext: true,
                        bookingRequest: request,
                        nextExtra: BookingConfirmedArgs(
                          bodyguard: guard,
                          guardName: guardName,
                          guardPhoto: photoPath,
                          startDate: firstSlot.date,
                          startTime: firstSlot.startTime,
                          endDate: firstSlot.date,
                          endTime: firstSlot.endTime,
                          hourlyRate: hourlyRate,
                        ),
                      ),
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
