import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/booking.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/timezone.extension.dart';
import '/core/services/launcher/app_launcher.service.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/company_bodyguards/presentation/widgets/company_bodyguard_avatar.widget.dart';
import '/features/company_bodyguards/presentation/widgets/company_bodyguard_review.panel.dart';
import '/features/reports/data/models/user_report_filters.model.dart';
import '/features/reports/di/user_report.providers.dart';
import '/features/reports/presentation/screens/user_reports_management.screen.dart';
import '/features/transactions/data/enums/transaction_reference_type.enum.dart';
import '/features/transactions/data/models/transaction_filters.model.dart';
import '/features/transactions/presentation/screens/transactions_management.screen.dart';
import '/features/users/data/models/bodyguard.model.dart';
import '/features/users/data/models/review.model.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/features/users/presentation/widgets/review.widgets.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/feedbacks/widgets/app_dialog.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/sections/app_detail_page.dart';
import '/shared/widgets/sections/app_detail_section.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../data/models/billing_window.model.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_location_share.model.dart';
import '../../data/models/booking_slot.model.dart';
import '../../di/booking.providers.dart';
import '../widgets/booking_status_chip.widget.dart';

/// Side panel with a booking's details, laid out like [UserDetailsScreen]:
/// a header card, then one [AppDetailSection] per topic.
///
/// The admin can open the customer, the company and each bodyguard.
class BookingDetailsScreen extends ConsumerWidget {
  const BookingDetailsScreen({super.key, required this.bookingId});

  final String bookingId;

  static Future<void> show({
    required BuildContext context,
    required String bookingId,
  }) {
    return AppSidePanel.showDetails(
      context: context,
      title: 'Booking Details',
      body: BookingDetailsScreen(bookingId: bookingId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncBooking = ref.watch(bookingDetailsProvider(bookingId));

    return asyncBooking.when(
      skipLoadingOnReload: true,
      loading: () => const AppStateView(type: AppViewType.loading),
      error: (_, _) => AppStateView(
        type: AppViewType.error,
        message: 'Failed to load booking details',
        subtitle: asyncBooking.errorMessage,
        actionText: 'Retry',
        onAction: () => ref.invalidate(bookingDetailsProvider(bookingId)),
      ),
      data: (booking) => _BookingDetailsBody(booking: booking),
    );
  }
}

class _BookingDetailsBody extends ConsumerWidget {
  const _BookingDetailsBody({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Money and reviews are shown only to roles that may read them.
    final canSeeFinancials = ref.can(
      PermissionResource.transactions,
      PermissionAction.read,
    );
    final canSeeReview = ref.can(
      PermissionResource.reviews,
      PermissionAction.read,
    );

    // An independent booking has no company to show.
    final customer = _CustomerSection(booking: booking);

    return AppDetailPage(
      children: [
        _BookingHeader(booking: booking),
        booking.hasCompany
            ? AppDetailColumns(
                first: customer,
                second: _CompanySection(booking: booking),
              )
            : customer,
        _BodyguardsSection(booking: booking),
        _ScheduleSection(booking: booking),
        if (canSeeFinancials)
          AppDetailColumns(
            first: _LocationSection(booking: booking),
            second: _FinancialSection(booking: booking),
          )
        else
          _LocationSection(booking: booking),
        if (canSeeReview && booking.review != null)
          _ReviewSection(review: booking.review!),
      ],
    );
  }
}

class _BookingHeader extends ConsumerWidget {
  const _BookingHeader({required this.booking});

  final BookingModel booking;

  /// The reports list, filtered to this booking.
  void _openReports(BuildContext context) {
    final router = GoRouter.of(context);
    // This panel may sit on another one (a report's details): close them all.
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route is! PopupRoute);
    router.go(
      UserReportsManagementScreen.route,
      extra: ReportBookingFilter(
        id: booking.id,
        bookingNumber: booking.bookingNumber,
      ),
    );
  }

  void _openTransactions(BuildContext context) {
    final router = GoRouter.of(context);
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route is! PopupRoute);
    router.go(
      TransactionsManagementScreen.route,
      extra: TransactionScopeFilter(
        referenceType: TransactionReferenceType.booking,
        referenceId: booking.id,
        label: 'Booking: ${booking.bookingNumber}',
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canSeeTransactions = ref.can(
      PermissionResource.transactions,
      PermissionAction.read,
    );
    final canSeeReports = ref.can(
      PermissionResource.reports,
      PermissionAction.read,
    );
    final canSeeUsers = ref.can(
      PermissionResource.users,
      PermissionAction.read,
    );
    final reportCount = canSeeReports
        ? ref.watch(bookingReportCountProvider(booking.id)).value ?? 0
        : 0;
    final colors = context.colors;
    final createdAt = booking.createdAt;
    final cancelledAt = booking.cancelledAt;
    final cancelledBy = booking.cancelledBy ?? '';
    final rejectionReason = booking.rejectionReason ?? '';
    final cancellationReason = booking.cancellationReason ?? '';

    return AppDetailHeader(
      title: booking.bookingNumber,
      copyValue: booking.bookingNumber,
      chips: [
        BookingStatusChip(booking: booking),
        AppChip(
          color: booking.hasCompany ? colors.secondary : colors.info,
          title: booking.hasCompany ? 'Company booking' : 'Independent',
          icon: booking.hasCompany
              ? Icons.business_outlined
              : Icons.security_outlined,
          size: AppChipSize.small,
        ),
      ],
      meta: [
        if (createdAt != null)
          'Booked ${createdAt.postDate} • ${createdAt.time12h}',
        if (cancelledAt != null)
          'Cancelled ${cancelledAt.postDate} • ${cancelledAt.time12h}',
      ].join('  ·  '),
      notes: [
        if (booking.status.isRejected)
          RejectionReasonNote(
            label: 'Rejection reason',
            reason: rejectionReason.isNotBlank
                ? rejectionReason
                : 'No reason recorded',
          ),
        if (booking.status.isCancelled)
          RejectionReasonNote(
            label: 'Cancellation reason',
            reason: cancellationReason.isNotBlank
                ? cancellationReason
                : 'No reason recorded',
          ),
      ],
      links: [
        if (canSeeTransactions)
          AppDetailLink(
            label: 'See Transactions',
            icon: Icons.receipt_long_outlined,
            onPressed: () => _openTransactions(context),
          ),
        if (reportCount > 0)
          AppDetailLink(
            label: 'See Reports ($reportCount)',
            icon: Icons.flag_outlined,
            onPressed: () => _openReports(context),
          ),
        if (canSeeUsers && booking.status.isCancelled && cancelledBy.isNotBlank)
          AppDetailLink(
            label: 'View who cancelled',
            icon: Icons.person_search_outlined,
            onPressed: () => UserDetailsScreen.showAsSidebar(
              context: context,
              userId: cancelledBy,
            ),
          ),
      ],
    );
  }
}

// ─── Sections ─────────────────────────────────────────────────────────────────

/// "View" button of a section that has a record of its own.
class _ViewButton extends StatelessWidget {
  const _ViewButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => AppDetailLink(
    label: 'View',
    icon: Icons.open_in_new_rounded,
    onPressed: onPressed,
  );
}

class _CustomerSection extends ConsumerWidget {
  const _CustomerSection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canOpen = ref.can(PermissionResource.users, PermissionAction.read);
    final customer = booking.customer;
    final phone = (customer?.phoneNumber ?? '').toE164(
      countryCode: customer?.phoneCode ?? '',
    );

    return AppDetailSection(
      title: 'Customer',
      icon: Icons.person_outline_rounded,
      trailing: canOpen
          ? _ViewButton(
              onPressed: () => UserDetailsScreen.showAsSidebar(
                context: context,
                userId: booking.customerId,
              ),
            )
          : null,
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

class _CompanySection extends ConsumerWidget {
  const _CompanySection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canOpen = ref.can(PermissionResource.users, PermissionAction.read);
    final company = booking.company;
    final companyUserId = company?.userId ?? '';
    final phone = (company?.companyPhoneNumber ?? '').toE164(
      countryCode: company?.companyPhoneCode ?? '',
    );

    return AppDetailSection(
      title: 'Security Company',
      icon: Icons.business_outlined,
      trailing: canOpen && companyUserId.isNotBlank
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

class _BodyguardsSection extends ConsumerWidget {
  const _BodyguardsSection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guards = booking.bodyguards;
    final canOpen = ref.can(PermissionResource.users, PermissionAction.read);

    return AppDetailSection(
      title: 'Assigned Bodyguards',
      subtitle: booking.guardsLabel,
      icon: Icons.groups_outlined,
      child: guards.isEmpty
          ? _EmptyNote(
              'The assigned bodyguards could not be found. They may have '
              'been removed.',
            )
          : _RowList(
              children: [
                for (final guard in guards)
                  _BodyguardRow(
                    guard: guard,
                    canOpen: canOpen,
                    locationShare: booking.locationShares
                        .where(
                          (s) =>
                              s.bodyguardId == guard.id &&
                              s.lat != null &&
                              s.lng != null,
                        )
                        .firstOrNull,
                  ),
              ],
            ),
    );
  }
}

/// Same row as the company's bodyguard list (company details).
class _BodyguardRow extends StatelessWidget {
  const _BodyguardRow({
    required this.guard,
    required this.canOpen,
    this.locationShare,
  });

  final BodyguardModel guard;

  /// Opening the account needs the Users permission.
  final bool canOpen;
  final BookingLocationShareModel? locationShare;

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
      onTap: canOpen ? () => _open(context) : null,
      leading: CompanyBodyguardAvatar(bodyguard: guard, size: 40),
      title: guard.name.isNotBlank ? guard.name : 'Unnamed',
      subtitle: details,
      trailing: [
        if (locationShare != null)
          AppDetailLink(
            label: 'See Last Location',
            icon: Icons.my_location_outlined,
            onPressed: () => AppLauncher.openGoogleMaps(
              locationShare!.lat!,
              locationShare!.lng!,
            ),
          ),
        AppChip(
          title: guard.status.label(),
          color: guard.status.color(context),
          size: AppChipSize.small,
        ),
        if (canOpen) const Icon(Icons.chevron_right_rounded),
      ],
    );
  }
}

class _ScheduleSection extends StatelessWidget {
  const _ScheduleSection({required this.booking});

  final BookingModel booking;

  List<List<BookingSlotModel>> _groupSlotsByDate(List<BookingSlotModel> slots) {
    final sorted = [...slots]
      ..sort((a, b) {
        final dateCmp =
            DateTime(
              a.startDate.year,
              a.startDate.month,
              a.startDate.day,
            ).compareTo(
              DateTime(b.startDate.year, b.startDate.month, b.startDate.day),
            );
        if (dateCmp != 0) return dateCmp;
        final startCmp = (a.startTime.hour * 60 + a.startTime.minute).compareTo(
          b.startTime.hour * 60 + b.startTime.minute,
        );
        if (startCmp != 0) return startCmp;
        return (a.endTime.hour * 60 + a.endTime.minute).compareTo(
          b.endTime.hour * 60 + b.endTime.minute,
        );
      });

    final grouped = <DateTime, List<BookingSlotModel>>{};
    for (final slot in sorted) {
      final key = DateTime(
        slot.startDate.year,
        slot.startDate.month,
        slot.startDate.day,
      );
      (grouped[key] ??= []).add(slot);
    }
    return grouped.values.toList();
  }

  List<BookingSlotModel> _uniqueSlots(List<BookingSlotModel> slots) {
    final seen = <String>{};
    final unique = <BookingSlotModel>[];
    for (final slot in slots) {
      final key =
          '${slot.startDate.year}-${slot.startDate.month}-${slot.startDate.day}|'
          '${slot.endDate.year}-${slot.endDate.month}-${slot.endDate.day}|'
          '${slot.startTime.hour}:${slot.startTime.minute}|'
          '${slot.endTime.hour}:${slot.endTime.minute}';
      if (seen.add(key)) {
        unique.add(slot);
      }
    }
    return unique;
  }

  @override
  Widget build(BuildContext context) {
    final slots = _uniqueSlots(booking.bookingSlots);
    final groups = _groupSlotsByDate(slots);
    // Slot times are the booking location's clock; say which zone it is.
    final zone = slots.isEmpty
        ? null
        : booking.timezone?.timezoneLabelAt(slots.first.startDate);

    return AppDetailSection(
      title: 'Schedule',
      subtitle:
          '${slots.length} slot${slots.length == 1 ? '' : 's'} • '
          '${booking.calculatedDuration.toStringAsFixed(1)} hrs total'
          '${zone == null ? '' : ' • Times in $zone'}',
      icon: Icons.event_note_outlined,
      child: groups.isEmpty
          ? const _EmptyNote('No slots recorded for this booking.')
          : _RowList(
              children: [
                for (final daySlots in groups) _DateSlotsCard(slots: daySlots),
              ],
            ),
    );
  }
}

class _DateSlotsCard extends StatelessWidget {
  const _DateSlotsCard({required this.slots});

  final List<BookingSlotModel> slots;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final first = slots.first;
    final totalHours = slots.fold<double>(0, (sum, s) => sum + s.hours);

    return QuickContainer(
      p: AppSpacing.md,
      radius: AppRadius.sm,
      color: colors.backgroundLight,
      border: Border.all(color: colors.borderLight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              QuickContainer(
                p: AppSpacing.sm,
                radius: AppRadius.sm,
                color: colors.primary.withValues(alpha: 0.1),
                child: Icon(
                  Icons.calendar_today_rounded,
                  size: AppSpacing.md,
                  color: colors.primary,
                ),
              ),
              AppSpacing.md.w,
              Expanded(
                child: Text(
                  first.dateRangeLabel,
                  style: context.textTheme.bodyMedium?.bold(),
                ),
              ),
              Text(
                '${totalHours.toStringAsFixed(1)} hrs',
                style: context.textTheme.bodyMedium?.bold(),
              ),
            ],
          ),
          AppSpacing.sm.h,
          for (int i = 0; i < slots.length; i++) ...[
            if (i > 0) AppSpacing.xs.h,
            Padding(
              padding: EdgeInsets.only(left: AppSpacing.md * 2 + AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      slots[i].timeRangeLabel,
                      style: context.textTheme.bodySmall?.colour(
                        colors.onSurfaceSecondary,
                      ),
                    ),
                  ),
                  if (slots.length > 1)
                    Text(
                      '${slots[i].hours.toStringAsFixed(1)} hrs',
                      style: context.textTheme.bodySmall?.colour(
                        colors.onSurfaceSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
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
      icon: Icons.location_on_outlined,
      items: [
        (
          label: 'Address',
          value: address.isNotBlank ? address : 'Not specified',
          icon: Icons.place_outlined,
        ),
        (
          label: 'Special Instructions',
          value: booking.specialInstructions,
          icon: Icons.notes_outlined,
        ),
      ],
      child: hasGps
          ? Align(
              alignment: Alignment.centerLeft,
              child: AppDetailLink(
                label: 'Open in Google Maps',
                icon: Icons.map_outlined,
                onPressed: () => AppLauncher.openGoogleMaps(
                  booking.latitude!,
                  booking.longitude!,
                ),
              ),
            )
          : null,
    );
  }
}

class _FinancialSection extends StatelessWidget {
  const _FinancialSection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final totalHourlyRate = booking.hourlyRates.isNotEmpty
        ? booking.hourlyRates.fold<double>(0.0, (sum, r) => sum + r)
        : (booking.calculatedDuration > 0
              ? booking.subtotalAmount / booking.calculatedDuration
              : 0.0);
    final providerPayout =
        (booking.totalAmount -
                booking.taxAmount +
                booking.discountAmount -
                booking.platformCommissionAmount)
            .clamp(0.0, double.infinity);
    // The platform funds the membership discount out of its commission.
    final platformNet =
        booking.platformCommissionAmount - booking.discountAmount;

    final billing = _billingOf(booking);
    final totalBilledHours = billing?.entries.fold<int>(
      0,
      (sum, e) => sum + e.windows.billedHours,
    );
    final isMultiGuardRange = billing != null && billing.entries.length > 1;
    final baseLabel = isMultiGuardRange
        ? 'Base (${totalBilledHours!} hrs)'
        : 'Base (${totalBilledHours ?? booking.calculatedDuration.round()} hrs × ${totalHourlyRate.toUsdAmount})';
    final rows = <(String, String)>[
      (baseLabel, booking.subtotalAmount.toUsdAmount),
      if (booking.discountAmount > 0)
        ('Discount', '- ${booking.discountAmount.toUsdAmount}'),
      (
        'Tax (${booking.taxPercent.toStringAsFixed(1)}%)',
        booking.taxAmount.toUsdAmount,
      ),
    ];
    final shares = <(String, String)>[
      (
        'Platform commission (${booking.platformCommission.toStringAsFixed(1)}%)',
        booking.platformCommissionAmount.toUsdAmount,
      ),
      if (booking.discountAmount > 0)
        (
          'Membership discount (paid by platform)',
          '- ${booking.discountAmount.toUsdAmount}',
        ),
      (
        platformNet < 0 ? 'Platform net (loss)' : 'Platform net',
        platformNet < 0
            ? '- ${(-platformNet).toUsdAmount}'
            : platformNet.toUsdAmount,
      ),
      (
        booking.companyId != null ? 'Company gets' : 'Bodyguard gets',
        providerPayout.toUsdAmount,
      ),
    ];

    final isRefunded = booking.status.isCancelled || booking.status.isRejected;

    return AppDetailSection(
      title: 'Payment',
      icon: Icons.receipt_long_outlined,
      child: Column(
        spacing: AppSpacing.sm,
        children: [
          for (var i = 0; i < rows.length; i++)
            _AmountRow(
              label: rows[i].$1,
              amount: rows[i].$2,
              info: i == 0 && billing != null
                  ? _BillingInfoButton(
                      start: billing.start,
                      end: billing.end,
                      entries: billing.entries,
                    )
                  : null,
            ),
          const Divider(height: 1),
          _AmountRow(
            label: 'Total charged',
            amount: booking.totalAmount.toUsdAmount,
            emphasised: true,
          ),
          const Divider(height: 1),
          if (isRefunded)
            _AmountRow(
              label: 'Refunded',
              amount: booking.totalAmount.toUsdAmount,
              emphasised: true,
              amountColor: context.colors.info,
            )
          else
            for (final (label, amount) in shares)
              _AmountRow(label: label, amount: amount),
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.amount,
    this.emphasised = false,
    this.amountColor,
    this.info,
  });

  final String label;
  final String amount;
  final bool emphasised;
  final Color? amountColor;
  final Widget? info;

  @override
  Widget build(BuildContext context) {
    final style = emphasised
        ? context.textTheme.titleSmall?.bold()
        : context.textTheme.bodyMedium;

    return Row(
      spacing: AppSpacing.md,
      children: [
        Expanded(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: emphasised
                      ? style
                      : style?.colour(context.colors.onSurfaceSecondary),
                ),
              ),
              if (info != null) ...[AppSpacing.xs.w, info!],
            ],
          ),
        ),
        Text(
          amount,
          style: amountColor != null ? style?.colour(amountColor!) : style,
        ),
      ],
    );
  }
}

typedef _BillingEntry = ({
  String name,
  double rate,
  List<BillingWindow> windows,
});

({DateTime start, DateTime end, List<_BillingEntry> entries})? _billingOf(
  BookingModel booking,
) {
  final slots = [
    for (final slot in booking.bookingSlots)
      if (slot.bodyguardId != null && slot.billingWindows.isNotEmpty) slot,
  ];
  if (slots.isEmpty) return null;

  String nameOf(String id) =>
      booking.bodyguards.where((g) => g.id == id).firstOrNull?.name ??
      'Bodyguard';
  double rateOf(String id) {
    final index = booking.bodyguardIds.indexOf(id);
    return index >= 0 && index < booking.hourlyRates.length
        ? booking.hourlyRates[index]
        : 0;
  }

  DateTime? minStart;
  DateTime? maxEnd;
  for (final slot in slots) {
    for (final w in slot.billingWindows) {
      if (minStart == null || w.start.isBefore(minStart)) minStart = w.start;
      if (maxEnd == null || w.end.isAfter(maxEnd)) maxEnd = w.end;
    }
  }
  if (minStart == null || maxEnd == null) return null;

  return (
    start: minStart,
    end: maxEnd,
    entries: [
      for (final slot in slots)
        (
          name: nameOf(slot.bodyguardId!),
          rate: rateOf(slot.bodyguardId!),
          windows: slot.billingWindows,
        ),
    ],
  );
}

class _BillingInfoButton extends StatelessWidget {
  const _BillingInfoButton({
    required this.start,
    required this.end,
    required this.entries,
  });

  final DateTime start;
  final DateTime end;
  final List<_BillingEntry> entries;

  String _worked(int minutes) => '${minutes ~/ 60}h ${minutes % 60}m';

  String _windowLabel(BillingWindow window) {
    final sameDay =
        window.start.year == window.end.year &&
        window.start.month == window.end.month &&
        window.start.day == window.end.day;
    final endText = sameDay
        ? window.end.time12h
        : '${window.end.readableDate}, ${window.end.time12h}';
    return '${window.start.readableDate}, ${window.start.time12h} – $endText';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkResponse(
      onTap: () => AppDialogs.show<void>(
        context: context,
        title: 'How hours are calculated',
        subtitle:
            '${start.readableDate} ${start.time12h} – '
            '${end.readableDate} ${end.time12h}',
        icon: Icon(Icons.calculate_rounded, color: colors.primary),
        maxWidth: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Billed hours are summed from each guard\'s working windows inside the booking range.',
              style: context.textTheme.bodySmall?.colour(
                colors.onSurfaceSecondary,
              ),
            ),
            AppSpacing.md.h,
            for (final entry in entries) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.name,
                      style: context.textTheme.titleSmall?.bold(),
                    ),
                  ),
                  Text(
                    (entry.rate * entry.windows.billedHours).toUsdAmount,
                    style: context.textTheme.titleSmall?.bold().colour(
                      colors.primary,
                    ),
                  ),
                ],
              ),
              AppSpacing.xs.h,
              for (final window in entry.windows) ...[
                QuickContainer(
                  p: AppSpacing.sm,
                  radius: AppRadius.sm,
                  color: colors.primary.withValues(alpha: 0.08),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.3),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: AppSpacing.md,
                        color: colors.primary,
                      ),
                      AppSpacing.sm.w,
                      Expanded(
                        child: Text(
                          _windowLabel(window),
                          style: context.textTheme.bodySmall?.semiBold(),
                        ),
                      ),
                      Text(
                        _worked(window.minutes),
                        style: context.textTheme.bodySmall?.semiBold().colour(
                          colors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.xs.h,
              ],
              if (entry.windows.isRounded)
                Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    'Worked ${_worked(entry.windows.minutes)}, rounded up to ${entry.windows.billedHours} hrs',
                    style: context.textTheme.bodySmall?.colour(
                      colors.onSurfaceSecondary,
                    ),
                  ),
                ),
              Text(
                '${entry.windows.billedHours} hrs × ${entry.rate.toUsdAmount} / hr',
                style: context.textTheme.bodySmall?.colour(
                  colors.onSurfaceSecondary,
                ),
              ),
              AppSpacing.md.h,
            ],
          ],
        ),
      ),
      child: Tooltip(
        message: 'How hours are calculated',
        child: Icon(
          Icons.info_outline_rounded,
          size: AppSpacing.md,
          color: colors.primary,
        ),
      ),
    );
  }
}

class _ReviewSection extends StatelessWidget {
  const _ReviewSection({required this.review});

  final ReviewModel review;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = review.reviewText?.trim() ?? '';

    return AppDetailSection(
      title: 'Review',
      icon: Icons.reviews_outlined,
      child: QuickContainer(
        p: AppSpacing.md,
        radius: AppRadius.sm,
        color: colors.backgroundLight,
        border: Border.all(color: colors.borderLight),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    review.customerName.isNotEmpty
                        ? review.customerName
                        : 'Customer',
                    style: context.textTheme.titleSmall?.bold(),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var star = 1; star <= 5; star++)
                      Icon(
                        Icons.star_rounded,
                        size: AppSpacing.md,
                        color: star <= review.rating
                            ? colors.primary
                            : colors.borderLight,
                      ),
                  ],
                ),
              ],
            ),
            AppSpacing.xs.h,
            Text(
              review.createdAt.readableDate,
              style: context.textTheme.bodySmall?.colour(
                colors.onSurfaceSecondary,
              ),
            ),
            if (text.isNotEmpty) ...[
              AppSpacing.sm.h,
              Text(
                text,
                style: context.textTheme.bodyMedium?.colour(colors.onSurface),
              ),
            ],
          ],
        ),
      ),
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
            for (final widget in trailing) ...[AppSpacing.sm.w, widget],
          ],
        ),
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Text(
        text,
        style: context.textTheme.bodyMedium?.colour(
          context.colors.onSurfaceSecondary,
        ),
      ),
    );
  }
}
