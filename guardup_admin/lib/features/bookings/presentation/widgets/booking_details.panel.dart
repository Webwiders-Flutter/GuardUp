import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/auth/di/auth.providers.dart';
import '/features/company_bodyguards/presentation/widgets/company_bodyguard_avatar.widget.dart';
import '/features/company_bodyguards/presentation/widgets/company_bodyguard_review.panel.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../../di/booking.providers.dart';

/// Side panel presenting full details, slot breakdown, customer, and financials of a booking.
class BookingDetailsPanel extends ConsumerWidget {
  final String bookingId;

  const BookingDetailsPanel({super.key, required this.bookingId});

  static Future<bool?> show({
    required BuildContext context,
    required String bookingId,
  }) {
    return AppSidePanel.show<bool>(
      context: context,
      title: 'Booking Details',
      subtitle: 'Audit trail, scheduled slots, and financial breakdown',
      width: 55.wPercent(context).clamp(480, 850),
      showFooter: false,
      body: BookingDetailsPanel(bookingId: bookingId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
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
    final canCancel =
        !booking.status.isCompleted && !booking.status.isCancelled;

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
                  color: booking.status.badgeColor(context),
                  title: booking.status.label,
                  icon: booking.status.icon,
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

              // Agency / Security Company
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
                                booking.isCompanyBooking
                                    ? Icons.business_outlined
                                    : Icons.security_outlined,
                                size: AppSpacing.md,
                                color: colors.secondary,
                              ),
                              AppSpacing.xs.w,
                              Text(
                                booking.isCompanyBooking
                                    ? 'Security Company'
                                    : 'Assignment Type',
                                style: context.textTheme.labelMedium
                                    ?.semiBold(),
                              ),
                            ],
                          ),
                          if (booking.isCompanyBooking &&
                              booking.company?.userId != null)
                            Tooltip(
                              message: 'Open company profile',
                              child: InkWell(
                                onTap: () => UserDetailsScreen.showAsSidebar(
                                  context: context,
                                  userId: booking.company!.userId,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(
                                    AppSpacing.xs / 2,
                                  ),
                                  child: Icon(
                                    Icons.open_in_new_rounded,
                                    size: AppSpacing.md,
                                    color: colors.secondary,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      AppSpacing.sm.h,
                      Text(
                        booking.companyDisplayName,
                        style: context.textTheme.bodyMedium?.semiBold(),
                      ),
                      AppSpacing.xs.h,
                      Text(
                        '${booking.guardCount} Guard${booking.guardCount > 1 ? 's' : ''} Assigned',
                        style: context.textTheme.bodySmall?.colour(
                          colors.onSurfaceSecondary,
                        ),
                      ),
                      if (booking.isCompanyBooking &&
                          booking.company?.userId != null) ...[
                        AppSpacing.sm.h,
                        InkWell(
                          onTap: () => UserDetailsScreen.showAsSidebar(
                            context: context,
                            userId: booking.company!.userId,
                          ),
                          child: Text(
                            'View Company Profile →',
                            style: context.textTheme.bodySmall
                                ?.semiBold()
                                .colour(colors.secondary),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),

          AppSpacing.lg.h,

          // ── Assigned Bodyguards Profile Section ─────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Assigned Bodyguards (${booking.bodyguards.isNotEmpty ? booking.bodyguards.length : booking.guardCount})',
                style: context.textTheme.titleSmall?.bold(),
              ),
              if (booking.bodyguards.isEmpty)
                Text(
                  '${booking.guardCount} Guard ID(s) on file',
                  style: context.textTheme.bodySmall?.colour(
                    colors.onSurfaceSecondary,
                  ),
                ),
            ],
          ),
          AppSpacing.sm.h,
          if (booking.bodyguards.isNotEmpty) ...[
            ...booking.bodyguards.map((guard) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: QuickContainer(
                  p: AppSpacing.md,
                  radius: AppRadius.md,
                  color: colors.surface,
                  border: Border.all(color: colors.borderLight),
                  child: Row(
                    children: [
                      CompanyBodyguardAvatar(bodyguard: guard, size: 48),
                      AppSpacing.md.w,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    guard.name.isNotEmpty
                                        ? guard.name
                                        : 'Assigned Bodyguard',
                                    style: context.textTheme.bodyMedium
                                        ?.semiBold(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                AppSpacing.xs.w,
                                AppChip(
                                  color: guard.status.color(context),
                                  title: guard.status.label(),
                                  size: AppChipSize.small,
                                ),
                              ],
                            ),
                            (AppSpacing.xs / 2).h,
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.xs / 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (guard.hourlyRate != null &&
                                    guard.hourlyRate! > 0)
                                  Text(
                                    '${guard.hourlyRate!.toUsdAmount} / hr',
                                    style: context.textTheme.bodySmall
                                        ?.medium()
                                        .colour(colors.primary),
                                  ),
                                if (guard.rating != null && guard.rating! > 0)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 14,
                                        color: Colors.amber,
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        guard.rating!.toStringAsFixed(1),
                                        style: context.textTheme.bodySmall
                                            ?.medium(),
                                      ),
                                    ],
                                  ),
                                if (guard.experienceYears != null &&
                                    guard.experienceYears! > 0)
                                  Text(
                                    '${guard.experienceYears} yrs exp',
                                    style: context.textTheme.bodySmall?.colour(
                                      colors.onSurfaceSecondary,
                                    ),
                                  ),
                                if (guard.company != null &&
                                    (guard.company!.companyName ?? '')
                                        .isNotEmpty)
                                  Text(
                                    guard.company!.companyName!,
                                    style: context.textTheme.bodySmall?.colour(
                                      colors.onSurfaceSecondary,
                                    ),
                                  ),
                                if ((guard.languages ?? '').isNotEmpty)
                                  Text(
                                    guard.languages!,
                                    style: context.textTheme.bodySmall?.colour(
                                      colors.onSurfaceSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      AppSpacing.sm.w,
                      AppButton.outline(
                        text: 'View Profile',
                        size: ButtonSize.small,
                        type: ButtonType.primary,
                        fullWidth: false,
                        leading: const Icon(Icons.badge_outlined, size: 16),
                        onPressed: () {
                          if (guard.userId != null &&
                              guard.userId!.isNotEmpty) {
                            UserDetailsScreen.showAsSidebar(
                              context: context,
                              userId: guard.userId!,
                            );
                          } else if (guard.companyId != null &&
                              guard.companyId!.isNotEmpty) {
                            CompanyBodyguardReviewPanel.show(
                              context: context,
                              bodyguardId: guard.id,
                            );
                          } else {
                            UserDetailsScreen.showAsSidebar(
                              context: context,
                              userId: guard.id,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            }),
          ] else ...[
            QuickContainer(
              p: AppSpacing.md,
              radius: AppRadius.md,
              color: colors.surface,
              border: Border.all(color: colors.borderLight),
              child: Row(
                children: [
                  Icon(Icons.shield_outlined, size: 36, color: colors.primary),
                  AppSpacing.md.w,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${booking.guardCount} Guard${booking.guardCount > 1 ? 's' : ''} Allocated',
                          style: context.textTheme.bodyMedium?.semiBold(),
                        ),
                        (AppSpacing.xs / 2).h,
                        Text(
                          'Guard ID: ${booking.bodyguardIds.join(', ')}',
                          style: context.textTheme.bodySmall?.colour(
                            colors.onSurfaceSecondary,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          AppSpacing.lg.h,

          // ── Financial Summary ──────────────────────────────────────────────
          Text(
            'Financial Breakdown',
            style: context.textTheme.titleSmall?.bold(),
          ),
          AppSpacing.sm.h,
          QuickContainer(
            p: AppSpacing.lg,
            radius: AppRadius.md,
            color: colors.surface,
            border: Border.all(color: colors.borderLight),
            child: Column(
              children: [
                _buildFinanceRow(
                  context,
                  label: 'Subtotal Amount',
                  value: booking.subtotalAmount.toUsdAmount,
                  colors: colors,
                ),
                if (booking.discountAmount > 0) ...[
                  AppSpacing.xs.h,
                  _buildFinanceRow(
                    context,
                    label: 'Discount',
                    value: '- ${booking.discountAmount.toUsdAmount}',
                    valueColor: colors.success,
                    colors: colors,
                  ),
                ],
                AppSpacing.xs.h,
                _buildFinanceRow(
                  context,
                  label: 'Tax (${booking.taxPercent.toStringAsFixed(1)}%)',
                  value: booking.taxAmount.toUsdAmount,
                  colors: colors,
                ),
                AppSpacing.xs.h,
                _buildFinanceRow(
                  context,
                  label:
                      'Platform Commission (${booking.platformCommission.toStringAsFixed(1)}%)',
                  value: booking.platformCommissionAmount.toUsdAmount,
                  valueColor: colors.info,
                  colors: colors,
                ),
                AppSpacing.md.h,
                Divider(color: colors.borderLight),
                AppSpacing.md.h,
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Amount',
                      style: context.textTheme.titleSmall?.bold(),
                    ),
                    Text(
                      booking.totalAmount.toUsdAmount,
                      style: context.textTheme.titleMedium?.bold().colour(
                        colors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          AppSpacing.lg.h,

          // ── Scheduled Slots ────────────────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Scheduled Slots (${booking.bookingSlots.length})',
                style: context.textTheme.titleSmall?.bold(),
              ),
              Text(
                'Total: ${booking.calculatedDuration.toStringAsFixed(1)} hrs',
                style: context.textTheme.labelMedium?.semiBold().colour(
                  colors.primary,
                ),
              ),
            ],
          ),
          AppSpacing.sm.h,
          if (booking.bookingSlots.isEmpty)
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadius.mdRadius,
                border: Border.all(color: colors.borderLight),
              ),
              child: Text(
                'No discrete slots recorded for this booking.',
                style: context.textTheme.bodySmall?.colour(
                  colors.onSurfaceSecondary,
                ),
              ),
            )
          else
            ...booking.bookingSlots.map(
              (slot) => Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: AppRadius.mdRadius,
                  border: Border.all(color: colors.borderLight),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.1),
                        borderRadius: AppRadius.smRadius,
                      ),
                      child: Icon(
                        Icons.calendar_today_rounded,
                        size: AppSpacing.md,
                        color: colors.primary,
                      ),
                    ),
                    AppSpacing.md.w,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slot.dateRangeLabel,
                            style: context.textTheme.bodyMedium?.semiBold(),
                          ),
                          AppSpacing.xs.h,
                          Row(
                            children: [
                              Text(
                                slot.timeRangeLabel,
                                style: context.textTheme.bodySmall?.colour(
                                  colors.onSurfaceSecondary,
                                ),
                              ),
                              if (slot.bodyguard != null) ...[
                                const Text(' • '),
                                Text(
                                  slot.bodyguard!.name.isNotEmpty
                                      ? slot.bodyguard!.name
                                      : 'Assigned Guard',
                                  style: context.textTheme.bodySmall
                                      ?.medium()
                                      .colour(colors.primary),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (slot.bodyguard != null) ...[
                      CompanyBodyguardAvatar(
                        bodyguard: slot.bodyguard!,
                        size: 32,
                      ),
                      AppSpacing.md.w,
                    ],
                    Text(
                      '${slot.hours.toStringAsFixed(1)} hrs',
                      style: context.textTheme.bodyMedium?.bold(),
                    ),
                  ],
                ),
              ),
            ),

          AppSpacing.lg.h,

          // ── Location & Special Instructions ────────────────────────────────
          Text(
            'Location & Instructions',
            style: context.textTheme.titleSmall?.bold(),
          ),
          AppSpacing.sm.h,
          QuickContainer(
            p: AppSpacing.md,
            radius: AppRadius.md,
            color: colors.surface,
            border: Border.all(color: colors.borderLight),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: AppSpacing.lg,
                      color: colors.error,
                    ),
                    AppSpacing.xs.w,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            booking.address ?? 'No physical address specified',
                            style: context.textTheme.bodyMedium?.medium(),
                          ),
                          if (booking.latitude != null &&
                              booking.longitude != null) ...[
                            AppSpacing.xs.h,
                            Text(
                              'GPS: ${booking.latitude}, ${booking.longitude}',
                              style: context.textTheme.bodySmall?.colour(
                                colors.onSurfaceSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                if (booking.specialInstructions != null &&
                    booking.specialInstructions!.trim().isNotEmpty) ...[
                  AppSpacing.md.h,
                  Divider(color: colors.borderLight),
                  AppSpacing.sm.h,
                  Text(
                    'Special Instructions:',
                    style: context.textTheme.labelSmall?.semiBold(),
                  ),
                  AppSpacing.xs.h,
                  Text(
                    booking.specialInstructions!,
                    style: context.textTheme.bodySmall?.colour(
                      colors.onSurfaceSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // ── Cancellation Info (if cancelled) ───────────────────────────────
          if (booking.status.isCancelled) ...[
            AppSpacing.lg.h,
            Text(
              'Cancellation Audit',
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reason: ${booking.cancellationReason ?? 'No reason recorded'}',
                    style: context.textTheme.bodyMedium?.medium().colour(
                      colors.error,
                    ),
                  ),
                  if (booking.cancelledAt != null) ...[
                    AppSpacing.xs.h,
                    Text(
                      'Cancelled on: ${booking.cancelledAt != null ? '${booking.cancelledAt!.postDate} • ${booking.cancelledAt!.time12h}' : '-'}',
                      style: context.textTheme.bodySmall?.colour(
                        colors.onSurfaceSecondary,
                      ),
                    ),
                  ],
                ],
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

  Widget _buildFinanceRow(
    BuildContext context, {
    required String label,
    required String value,
    Color? valueColor,
    required dynamic colors,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: context.textTheme.bodySmall?.colour(colors.onSurfaceSecondary),
        ),
        Text(
          value,
          style: context.textTheme.bodySmall?.semiBold().colour(
            valueColor ?? colors.onSurface,
          ),
        ),
      ],
    );
  }

  Future<void> _showCancelDialog(
    BuildContext context,
    WidgetRef ref,
    BookingModel booking,
  ) async {
    final result = await AppPopup.showRejectWithReason(
      context,
      title: 'Cancel Booking',
      message:
          'Are you sure you want to cancel booking ${booking.bookingNumber}?',
      confirmLabel: 'Cancel Booking',
      hintText: 'Enter reason for cancellation...',
    );

    final reason = result?.data;
    if (result?.action != PopupAction.confirm ||
        reason == null ||
        reason.trim().isEmpty ||
        !context.mounted) {
      return;
    }

    final adminUserId = ref.read(authRepositoryProvider).currentUserId ?? '';

    try {
      final now = DateTime.now().toUtc();
      await ref
          .read(bookingRepositoryProvider)
          .cancelBooking(
            booking.id,
            reason: reason.trim(),
            cancelledBy: adminUserId,
          );

      // Locally update item inside list across all applicable status tabs
      ref
          .read(bookingControllerProvider(null).notifier)
          .updateLocalCancelled(
            booking.id,
            reason: reason.trim(),
            cancelledBy: adminUserId,
            cancelledAt: now,
          );
      ref
          .read(bookingControllerProvider(booking.status).notifier)
          .updateLocalCancelled(
            booking.id,
            reason: reason.trim(),
            cancelledBy: adminUserId,
            cancelledAt: now,
          );
      ref
          .read(bookingControllerProvider(BookingStatus.cancelled).notifier)
          .updateLocalCancelled(
            booking.id,
            reason: reason.trim(),
            cancelledBy: adminUserId,
            cancelledAt: now,
          );

      // Refresh details panel in place
      ref.invalidate(bookingDetailsProvider(booking.id));

      if (context.mounted) {
        AppSnackbar.show(
          message: 'Booking cancelled successfully',
          type: SnackbarType.success,
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.show(
          message: 'Failed to cancel booking: $e',
          type: SnackbarType.error,
        );
      }
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    BookingModel booking,
  ) async {
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: 'Booking ${booking.bookingNumber}',
    );

    if (result?.action == PopupAction.confirm && context.mounted) {
      try {
        Navigator.of(context).pop(true);

        await ref.read(bookingRepositoryProvider).deleteBooking(booking.id);

        // Remove from the list locally across both 'All' and status tabs
        ref
            .read(bookingControllerProvider(null).notifier)
            .removeBookingById(booking.id);
        ref
            .read(bookingControllerProvider(booking.status).notifier)
            .removeBookingById(booking.id);

        AppSnackbar.show(
          message: 'Booking ${booking.bookingNumber} deleted successfully',
          type: SnackbarType.success,
        );
      } catch (e) {
        AppSnackbar.show(
          message: 'Failed to delete booking: $e',
          type: SnackbarType.error,
        );
      }
    }
  }
}
