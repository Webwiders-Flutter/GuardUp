import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/booking.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/layout.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/company_bodyguards/presentation/widgets/company_bodyguard_avatar.widget.dart';
import '/features/company_bodyguards/presentation/widgets/company_bodyguard_review.panel.dart';
import '/features/users/data/models/bodyguard.model.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/features/users/presentation/widgets/review.widgets.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/sections/app_detail_section.dart';
import '/shared/widgets/sections/app_metric_card.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_slot.model.dart';
import '../../di/booking.providers.dart';
import 'booking_status_chip.widget.dart';

/// Side panel with a booking's details, laid out like [UserDetailsScreen]:
/// a hero card, quick stats, then one [AppDetailSection] per topic.
///
/// The admin can open the customer, the company and each bodyguard.
class BookingDetailsPanel extends ConsumerWidget {
  const BookingDetailsPanel({super.key, required this.bookingId});

  final String bookingId;

  static Future<void> show({
    required BuildContext context,
    required String bookingId,
  }) {
    return AppSidePanel.show<void>(
      context: context,
      title: 'Booking Details',
      subtitle: 'Parties, schedule, location and financial breakdown',
      width: 75.wPercent(context),
      showFooter: false,
      body: BookingDetailsPanel(bookingId: bookingId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncBooking = ref.watch(bookingDetailsProvider(bookingId));

    return asyncBooking.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xxl),
          child: CircularProgressIndicator.adaptive(),
        ),
      ),
      error: (error, _) => Center(
        child: AppStateView.error(
          message: 'Failed to load booking details',
          subtitle: error.toString(),
          actionText: 'Retry',
          onAction: () => ref.invalidate(bookingDetailsProvider(bookingId)),
        ),
      ),
      data: (booking) {
        if (booking == null) {
          return const SizedBox.shrink();
        }
        return _buildContent(context, ref, booking, colors);
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    BookingModel booking,
    dynamic colors,
  ) {
    final canCancel = !booking.isCompleted && !booking.status.isCancelled;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header Card ───────────────────────────────────────────────────
          QuickContainer(
            p: AppSpacing.lg,
            radius: AppRadius.md,
            color: colors.surface,
            border: Border.all(color: colors.borderLight),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            booking.bookingNumber,
                            style: context.textTheme.titleMedium?.bold(),
                          ),
                          AppSpacing.sm.w,
                          InkWell(
                            onTap: () {
                              Clipboard.setData(
                                ClipboardData(text: booking.bookingNumber),
                              );
                              AppSnackbar.show(
                                message: 'Booking number copied to clipboard',
                                type: SnackbarType.info,
                              );
                            },
                            child: Icon(
                              Icons.copy_rounded,
                              size: AppSpacing.md,
                              color: colors.onSurfaceSecondary,
                            ),
                          ),
                        ],
                      ),
                      AppSpacing.xs.h,
                      Text(
                        'Created on ${booking.createdAt != null ? '${booking.createdAt!.postDate} • ${booking.createdAt!.time12h}' : '-'}',
                        style: context.textTheme.bodySmall?.colour(
                          colors.onSurfaceSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                AppChip(
                  color: booking.displayBadgeColor(context),
                  title: booking.displayStatusLabel,
                  icon: booking.displayBadgeIcon,
                  size: AppChipSize.medium,
                ),
              ],
            ),
          ),

          AppSpacing.lg.h,

          // ── Parties (Customer & Company) ──────────────────────────────────
          Text('Parties Involved', style: context.textTheme.titleSmall?.bold()),
          AppSpacing.sm.h,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Customer
              Expanded(
                child: QuickContainer(
                  p: AppSpacing.md,
                  radius: AppRadius.md,
                  color: colors.surface,
                  border: Border.all(color: colors.borderLight),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.person_outline_rounded,
                                size: AppSpacing.md,
                                color: colors.primary,
                              ),
                              AppSpacing.xs.w,
                              Text(
                                'Customer',
                                style: context.textTheme.labelMedium
                                    ?.semiBold(),
                              ),
                            ],
                          ),
                          Tooltip(
                            message: 'Open user profile',
                            child: InkWell(
                              onTap: () => UserDetailsScreen.showAsSidebar(
                                context: context,
                                userId: booking.customerId,
                              ),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              child: Padding(
                                padding: const EdgeInsets.all(
                                  AppSpacing.xs / 2,
                                ),
                                child: Icon(
                                  Icons.open_in_new_rounded,
                                  size: AppSpacing.md,
                                  color: colors.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      AppSpacing.sm.h,
                      InkWell(
                        onTap: () => UserDetailsScreen.showAsSidebar(
                          context: context,
                          userId: booking.customerId,
                        ),
                        child: Text(
                          booking.customerDisplayName,
                          style: context.textTheme.bodyMedium
                              ?.semiBold()
                              .colour(colors.primary),
                        ),
                      ),
                      if (booking.customer?.email != null) ...[
                        AppSpacing.xs.h,
                        Text(
                          booking.customer!.email,
                          style: context.textTheme.bodySmall?.colour(
                            colors.onSurfaceSecondary,
                          ),
                        ),
                      ],
                      if (booking.customer?.phoneNumber != null) ...[
                        AppSpacing.xs.h,
                        Text(
                          '${booking.customer!.phoneCode} ${booking.customer!.phoneNumber}',
                          style: context.textTheme.bodySmall?.colour(
                            colors.onSurfaceSecondary,
                          ),
                        ),
                      ],
                      AppSpacing.sm.h,
                      InkWell(
                        onTap: () => UserDetailsScreen.showAsSidebar(
                          context: context,
                          userId: booking.customerId,
                        ),
                        child: Text(
                          'View User Details →',
                          style: context.textTheme.bodySmall?.semiBold().colour(
                            colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              AppSpacing.md.w,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          booking.bookingNumber,
                          style: context.textTheme.titleMedium?.bold(),
                        ),
                        BookingStatusChip(booking: booking),
                        AppChip(
                          color: booking.hasCompany
                              ? colors.secondary
                              : colors.info,
                          title: booking.hasCompany
                              ? 'Company booking'
                              : 'Independent',
                          icon: booking.hasCompany
                              ? Icons.business_outlined
                              : Icons.security_outlined,
                          size: AppChipSize.small,
                        ),
                        _CopyChip(
                          text: booking.bookingNumber,
                          label: 'Booking number',
                        ),
                      ],
                    ),
                    AppSpacing.sm.h,
                    Text(
                      createdAt == null
                          ? 'Created date unknown'
                          : 'Created on ${createdAt.postDate} • ${createdAt.time12h}',
                      style: context.textTheme.bodyMedium?.colour(
                        colors.onSurfaceSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (booking.status.isRejected) ...[
            AppSpacing.md.h,
            RejectionReasonNote(
              label: 'Rejection reason',
              reason: rejectionReason.isNotBlank
                  ? rejectionReason
                  : 'No reason recorded',
            ),
          ],
          if (booking.status.isCancelled) ...[
            AppSpacing.md.h,
            RejectionReasonNote(
              label: 'Cancellation reason',
              reason: cancellationReason.isNotBlank
                  ? cancellationReason
                  : 'No reason recorded',
            ),
          ],
          // TODO(bookings): will remove this (temporary admin actions).
          AppSpacing.md.h,
          Divider(color: colors.borderLight.withValues(alpha: 0.6), height: 1),
          AppSpacing.md.h,
          _BookingActionsBar(booking: booking),
        ],
      ),
    );
  }
}

/// "Copy" pill, as on the user details hero.
class _CopyChip extends StatelessWidget {
  const _CopyChip({required this.text, required this.label});

  final String text;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: () {
        Clipboard.setData(ClipboardData(text: text));
        AppSnackbar.show(
          message: '$label copied to clipboard',
          type: SnackbarType.success,
        );
      },
      borderRadius: AppRadius.fullRadius,
      child: QuickContainer(
        px: AppSpacing.sm,
        py: AppSpacing.xs / 2,
        radius: AppRadius.full,
        color: colors.backgroundLight,
        border: Border.all(color: colors.borderLight),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Copy',
              style: context.textTheme.bodySmall?.semiBold().colour(
                colors.onSurfaceSecondary,
              ),
            ),
            AppSpacing.xs.w,
            Icon(
              Icons.copy_rounded,
              size: AppSpacing.md,
              color: colors.onSurfaceSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingQuickStats extends StatelessWidget {
  const _BookingQuickStats({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final slots = booking.bookingSlots.length;

    return Row(
      spacing: AppSpacing.sm,
      children: [
        Expanded(
          child: AppMetricCard(
            label: 'Total Amount',
            value: booking.totalAmount.toUsdAmount,
            icon: Icons.payments_outlined,
            color: colors.primary,
          ),
        ),
        Expanded(
          child: AppMetricCard(
            label: 'Duration',
            value: '${booking.calculatedDuration.toStringAsFixed(1)} hrs',
            icon: Icons.schedule_outlined,
            color: colors.secondary,
          ),
        ),
        Expanded(
          child: AppMetricCard(
            label: 'Bodyguards',
            value: booking.guardsLabel,
            icon: Icons.shield_outlined,
            color: colors.info,
          ),
        ),
        Expanded(
          child: AppMetricCard(
            label: 'Schedule',
            value: '$slots slot${slots == 1 ? '' : 's'}',
            icon: Icons.event_note_outlined,
            color: colors.warning,
          ),
        ),
      ],
    );
  }
}

// ─── Sections ─────────────────────────────────────────────────────────────────

/// Small outline "View" button used as a section trailing / row action.
class _ViewButton extends StatelessWidget {
  const _ViewButton({required this.onPressed, this.text = 'View'});

  final VoidCallback onPressed;
  final String text;

  @override
  Widget build(BuildContext context) {
    return AppButton.outline(
      text: text,
      size: .small,
      type: .primary,
      fullWidth: false,
      trailing: const Icon(Icons.open_in_new_rounded, size: AppSpacing.md),
      onPressed: onPressed,
    );
  }
}

class _CustomerSection extends StatelessWidget {
  const _CustomerSection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final customer = booking.customer;
    final phone = (customer?.phoneNumber ?? '').toE164(
      countryCode: customer?.phoneCode ?? '',
    );

    return AppDetailSection(
      title: 'Customer',
      subtitle: 'Who booked the protection',
      icon: Icons.person_outline_rounded,
      trailing: _ViewButton(
        onPressed: () => UserDetailsScreen.showAsSidebar(
          context: context,
          userId: booking.customerId,
        ),
      ),
      items: [
        (
          label: 'Name',
          value: booking.customerDisplayName,
          icon: Icons.person_outline,
        ),
        (label: 'Email', value: customer?.email, icon: Icons.email_outlined),
        (label: 'Phone', value: phone, icon: Icons.phone_outlined),
      ],
    );
  }
}

class _CompanySection extends StatelessWidget {
  const _CompanySection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final company = booking.company;
    final companyUserId = company?.userId ?? '';
    final phone = (company?.companyPhoneNumber ?? '').toE164(
      countryCode: company?.companyPhoneCode ?? '',
    );

    return AppDetailSection(
      title: 'Security Company',
      subtitle: booking.hasCompany
          ? 'Booked through this company'
          : 'Independent bodyguards, no company',
      icon: Icons.business_outlined,
      trailing: companyUserId.isNotBlank
          ? _ViewButton(
              onPressed: () => UserDetailsScreen.showAsSidebar(
                context: context,
                userId: companyUserId,
              ),
            )
          : null,
      items: [
        (
          label: 'Company',
          value: booking.companyDisplayName,
          icon: Icons.business_outlined,
        ),
        (label: 'Company Phone', value: phone, icon: Icons.phone_outlined),
      ],
    );
  }
}

class _BodyguardsSection extends StatelessWidget {
  const _BodyguardsSection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final guards = booking.bodyguards;

    return AppDetailSection(
      title: 'Assigned Bodyguards',
      subtitle: '${booking.guardsLabel} on this booking',
      icon: Icons.groups_outlined,
      child: guards.isEmpty
          ? _EmptyNote(
              'The assigned bodyguards could not be found. They may have '
              'been removed.',
            )
          : _RowList(
              children: [
                for (final guard in guards) _BodyguardRow(guard: guard),
              ],
            ),
    );
  }
}

/// Same row as the company's bodyguard list (company details).
class _BodyguardRow extends StatelessWidget {
  const _BodyguardRow({required this.guard});

  final BodyguardModel guard;

  /// A self-registered guard has an account (user details); a company
  /// bodyguard has none (company bodyguard panel).
  void _open(BuildContext context) {
    final userId = guard.userId ?? '';
    if (userId.isNotBlank) {
      UserDetailsScreen.showAsSidebar(context: context, userId: userId);
    } else {
      CompanyBodyguardReviewPanel.show(context: context, bodyguardId: guard.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rate = guard.hourlyRate ?? 0;
    final companyName = guard.company?.companyName ?? '';
    final details = [
      rate > 0 ? '${rate.toUsdAmount} / hr' : 'Rate not set',
      if ((guard.experienceYears ?? 0) > 0) '${guard.experienceYears} yrs exp',
      if (companyName.isNotBlank) companyName,
    ].join(' • ');

    return _Row(
      onTap: () => _open(context),
      leading: CompanyBodyguardAvatar(bodyguard: guard, size: 40),
      title: guard.name.isNotBlank ? guard.name : 'Unnamed',
      subtitle: details,
      trailing: [
        AppChip(
          title: guard.status.label(),
          color: guard.status.color(context),
          size: AppChipSize.small,
        ),
        _ViewButton(onPressed: () => _open(context)),
      ],
    );
  }
}

class _ScheduleSection extends StatelessWidget {
  const _ScheduleSection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final slots = booking.bookingSlots;

    return AppDetailSection(
      title: 'Schedule',
      subtitle:
          '${slots.length} slot${slots.length == 1 ? '' : 's'} • '
          '${booking.calculatedDuration.toStringAsFixed(1)} hrs total',
      icon: Icons.event_note_outlined,
      child: slots.isEmpty
          ? const _EmptyNote('No slots recorded for this booking.')
          : _RowList(
              children: [for (final slot in slots) _SlotRow(slot: slot)],
            ),
    );
  }
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({required this.slot});

  final BookingSlotModel slot;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final guard = slot.bodyguard;

    return _Row(
      leading: QuickContainer(
        p: AppSpacing.sm,
        radius: AppRadius.sm,
        color: colors.primary.withValues(alpha: 0.1),
        child: Icon(
          Icons.calendar_today_rounded,
          size: AppSpacing.md,
          color: colors.primary,
        ),
      ),
      title: slot.dateRangeLabel,
      subtitle: [
        slot.timeRangeLabel,
        if (guard != null)
          guard.name.isNotBlank ? guard.name : 'Assigned guard',
      ].join(' • '),
      trailing: [
        Text(
          '${slot.hours.toStringAsFixed(1)} hrs',
          style: context.textTheme.bodyMedium?.bold(),
        ),
      ],
    );
  }
}

class _LocationSection extends StatelessWidget {
  const _LocationSection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final address = booking.address ?? '';
    final hasGps = booking.latitude != null && booking.longitude != null;

    return AppDetailSection(
      title: 'Location & Instructions',
      subtitle: 'Where the protection takes place',
      icon: Icons.location_on_outlined,
      items: [
        (
          label: 'Address',
          value: address.isNotBlank ? address : 'Not specified',
          icon: Icons.place_outlined,
        ),
        (
          label: 'GPS',
          value: hasGps ? '${booking.latitude}, ${booking.longitude}' : null,
          icon: Icons.my_location_outlined,
        ),
        (
          label: 'Special Instructions',
          value: booking.specialInstructions,
          icon: Icons.notes_outlined,
        ),
      ],
    );
  }
}

class _FinancialSection extends StatelessWidget {
  const _FinancialSection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    return AppDetailSection(
      title: 'Financial Breakdown',
      subtitle: 'Totals charged to the customer',
      icon: Icons.receipt_long_outlined,
      items: [
        (
          label: 'Subtotal',
          value: booking.subtotalAmount.toUsdAmount,
          icon: Icons.receipt_outlined,
        ),
        (
          label: 'Discount',
          value: booking.discountAmount > 0
              ? '- ${booking.discountAmount.toUsdAmount}'
              : null,
          icon: Icons.local_offer_outlined,
        ),
        (
          label: 'Tax (${booking.taxPercent.toStringAsFixed(1)}%)',
          value: booking.taxAmount.toUsdAmount,
          icon: Icons.account_balance_outlined,
        ),
        (
          label:
              'Platform Commission (${booking.platformCommission.toStringAsFixed(1)}%)',
          value: booking.platformCommissionAmount.toUsdAmount,
          icon: Icons.percent_rounded,
        ),
        (
          label: 'Total Amount',
          value: booking.totalAmount.toUsdAmount,
          icon: Icons.payments_outlined,
        ),
      ],
    );
  }
}

class _CancellationSection extends StatelessWidget {
  const _CancellationSection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final cancelledAt = booking.cancelledAt;
    final cancelledBy = booking.cancelledBy ?? '';

    return AppDetailSection(
      title: 'Cancellation',
      subtitle: 'When and by whom the booking was cancelled',
      icon: Icons.cancel_outlined,
      iconColor: context.colors.error,
      trailing: cancelledBy.isNotBlank
          ? _ViewButton(
              text: 'View who cancelled',
              onPressed: () => UserDetailsScreen.showAsSidebar(
                context: context,
                userId: cancelledBy,
              ),
            )
          : null,
      items: [
        (
          label: 'Reason',
          value: booking.cancellationReason ?? 'No reason recorded',
          icon: Icons.notes_outlined,
        ),
        (
          label: 'Cancelled On',
          value: cancelledAt == null
              ? null
              : '${cancelledAt.postDate} • ${cancelledAt.time12h}',
          icon: Icons.event_busy_outlined,
        ),
      ],
    );
  }
}

// ─── Row building blocks ──────────────────────────────────────────────────────

class _RowList extends StatelessWidget {
  const _RowList({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(spacing: AppSpacing.sm, children: children);
  }
}

/// A list row inside a section, styled like the company bodyguards list.
class _Row extends StatelessWidget {
  const _Row({
    required this.leading,
    required this.title,
    required this.subtitle,
    this.trailing = const [],
    this.onTap,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final List<Widget> trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.smRadius,
      child: QuickContainer(
        p: AppSpacing.md,
        radius: AppRadius.sm,
        color: colors.backgroundLight,
        border: Border.all(color: colors.borderLight),
        child: Row(
          children: [
            leading,
            AppSpacing.md.w,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.textTheme.bodyMedium?.bold(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  (AppSpacing.xs / 2).h,
                  Text(
                    subtitle,
                    style: context.textTheme.bodySmall?.colour(
                      colors.onSurfaceSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],

          // ── Rejection Audit ────────────────────────────────────────────────
          if (booking.status.isRejected ||
              (booking.rejectionReason ?? '').isNotEmpty) ...[
            AppSpacing.lg.h,
            Text(
              'Rejection Audit',
              style: context.textTheme.titleSmall?.bold().colour(colors.error),
            ),
            AppSpacing.sm.h,
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colors.error.withValues(alpha: 0.05),
                borderRadius: AppRadius.mdRadius,
                border: Border.all(color: colors.error.withValues(alpha: 0.3)),
              ),
              child: Text(
                'Reason: ${booking.rejectionReason ?? 'No reason recorded'}',
                style: context.textTheme.bodyMedium?.medium().colour(
                  colors.error,
                ),
              ),
            ),
          ],

          // ── Actions Footer ─────────────────────────────────────────────────
          AppSpacing.xxl.h,
          Row(
            children: [
              if (canCancel) ...[
                Expanded(
                  child: AppButton(
                    text: 'Cancel Booking',
                    type: ButtonType.warning,
                    leading: const Icon(
                      Icons.cancel_outlined,
                      size: AppSpacing.md,
                    ),
                    onPressed: () => _showCancelDialog(context, ref, booking),
                  ),
                ),
                AppSpacing.md.w,
              ],
              Expanded(
                child: AppButton(
                  text: 'Delete Booking',
                  type: ButtonType.danger,
                  leading: const Icon(
                    Icons.delete_outline_rounded,
                    size: AppSpacing.md,
                  ),
                  onPressed: () => _confirmDelete(context, ref, booking),
                ),
              ),
            ],
          ),

          AppSpacing.xxl.h,
        ],
      ),
    );
  }
}

// ─── Temporary actions ────────────────────────────────────────────────────────

// TODO(bookings): will remove this. Admin cancel / delete is temporary; the
// admin will only view bookings.
/// Cancel (pending or confirmed, not yet completed) and delete, styled like
/// the user details actions bar.
class _BookingActionsBar extends ConsumerWidget {
  const _BookingActionsBar({required this.booking});

  final BookingModel booking;

  bool get _canCancel =>
      (booking.status.isPending || booking.status.isConfirmed) &&
      !booking.isCompleted;

  Future<void> _onCancel(BuildContext context, WidgetRef ref) async {
    final result = await AppPopup.showRejectWithReason(
      context,
      title: 'Cancel Booking',
      message:
          'Cancel booking ${booking.bookingNumber}? The reason is kept '
          'on the booking.',
      confirmLabel: 'Cancel Booking',
      hintText: 'Enter reason for cancellation...',
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm ||
        reason == null ||
        reason.isBlank ||
        !context.mounted) {
      return;
    }

    final provider = bookingActionControllerProvider(booking.id);
    final subscription = ref.listenManual(provider, (_, _) {});
    try {
      await ref.read(provider.notifier).cancel(reason);
      if (context.mounted) {
        ref
            .read(provider)
            .handleResult(
              successMessage: 'Booking ${booking.bookingNumber} cancelled',
              fallbackErrorMessage: 'Failed to cancel booking',
            );
      }
    } finally {
      subscription.close();
    }
  }

  Future<void> _onDelete(BuildContext context, WidgetRef ref) async {
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: 'Booking ${booking.bookingNumber}',
    );
    if (result?.action != PopupAction.confirm || !context.mounted) return;

    final provider = bookingActionControllerProvider(booking.id);
    final subscription = ref.listenManual(provider, (_, _) {});
    try {
      await ref.read(provider.notifier).delete();
      final deleted = ref
          .read(provider)
          .handleResult(
            successMessage: 'Booking ${booking.bookingNumber} deleted',
            fallbackErrorMessage: 'Failed to delete booking',
          );
      if (deleted && context.mounted) Navigator.of(context).pop();
    } finally {
      subscription.close();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isBusy = ref
        .watch(bookingActionControllerProvider(booking.id))
        .isLoading;

    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (_canCancel)
          AppButton.outline(
            text: 'Cancel Booking',
            type: .warning,
            size: .small,
            fullWidth: false,
            onPressed: isBusy ? null : () => _onCancel(context, ref),
            trailing: const Icon(Icons.cancel_outlined, size: AppSpacing.md),
          ),
        AppButton.outline(
          text: 'Delete Booking',
          type: .danger,
          size: .small,
          fullWidth: false,
          onPressed: isBusy ? null : () => _onDelete(context, ref),
          trailing: const Icon(
            Icons.delete_outline_rounded,
            size: AppSpacing.md,
          ),
        ),
      ],
    );
  }
}
