import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_spacing.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/booking.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/user_report.extension.dart';
import '/features/bookings/data/models/booking.model.dart';
import '/features/bookings/presentation/screens/booking_details.screen.dart';
import '/features/bookings/presentation/widgets/booking_status_chip.widget.dart';
import '/features/users/data/models/user_model.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/app_detail_page.dart';
import '/shared/widgets/sections/app_detail_section.dart';
import '/shared/widgets/sections/app_detail_tile.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../data/enums/user_report_status.enum.dart';
import '../../data/models/user_report.model.dart';
import '../../di/user_report.providers.dart';
import '../widgets/report_chat.widget.dart';
import '../widgets/user_report_status_chip.widget.dart';

/// Side panel with one report: both parties, the booking, the chat and other
/// reports against the same account. The admin moves it through review.
class UserReportDetailsScreen extends ConsumerWidget {
  const UserReportDetailsScreen({super.key, required this.reportId});

  final String reportId;

  /// Completes when the panel is closed.
  static Future<void> show({
    required BuildContext context,
    required String reportId,
  }) {
    return AppSidePanel.showDetails(
      context: context,
      title: 'Report Details',
      body: UserReportDetailsScreen(reportId: reportId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncReport = ref.watch(userReportDetailsProvider(reportId));

    return asyncReport.when(
      skipLoadingOnReload: true,
      loading: () => const AppStateView(type: AppViewType.loading),
      error: (_, _) => AppStateView(
        type: AppViewType.error,
        message: 'Failed to load the report',
        subtitle: asyncReport.errorMessage,
        actionText: 'Retry',
        onAction: () => ref.invalidate(userReportDetailsProvider(reportId)),
      ),
      data: (report) => _ReportBody(report: report),
    );
  }
}

class _ReportBody extends ConsumerWidget {
  const _ReportBody({required this.report});

  final UserReportModel report;

  Future<void> _move(
    BuildContext context,
    WidgetRef ref,
    UserReportStatus status, {
    required String successMessage,
    String? adminNote,
  }) async {
    final provider = userReportReviewControllerProvider(report.id);
    final saved = await ref
        .read(provider.notifier)
        .moveTo(status, adminNote: adminNote);
    if (!context.mounted) return;
    AppSnackbar.show(
      message: saved ? successMessage : ref.read(provider).errorMessage,
      type: saved ? SnackbarType.success : SnackbarType.error,
    );
  }

  /// Closing a report always records why.
  Future<void> _close(
    BuildContext context,
    WidgetRef ref,
    UserReportStatus status, {
    required String title,
    required String message,
    required String hintText,
  }) async {
    final result = await AppPopup.showRejectWithReason(
      context,
      title: title,
      message: message,
      confirmLabel: title,
      hintText: hintText,
    );
    final note = result?.data;
    if (result?.action != PopupAction.confirm || note == null) return;
    if (!context.mounted) return;
    await _move(
      context,
      ref,
      status,
      adminNote: note,
      successMessage: 'Report marked ${status.label()}',
    );
  }

  List<Widget> _actions(BuildContext context, WidgetRef ref, bool isSaving) {
    final status = report.status;

    if (!ref.can(PermissionResource.reports, PermissionAction.update)) {
      return const [];
    }

    if (status.isClosed) {
      return [
        AppButton.outline(
          text: 'Reopen',
          type: .primary,
          size: .small,
          fullWidth: false,
          onPressed: isSaving
              ? null
              : () => _move(
                  context,
                  ref,
                  UserReportStatus.inReview,
                  successMessage: 'Report reopened',
                ),
        ),
      ];
    }

    return [
      if (status.isPending)
        AppButton.outline(
          text: 'Start Review',
          type: .primary,
          size: .small,
          fullWidth: false,
          onPressed: isSaving
              ? null
              : () => _move(
                  context,
                  ref,
                  UserReportStatus.inReview,
                  successMessage: 'Report is in review',
                ),
        ),
      AppButton.outline(
        text: 'Dismiss',
        type: .danger,
        size: .small,
        fullWidth: false,
        onPressed: isSaving
            ? null
            : () => _close(
                context,
                ref,
                UserReportStatus.dismissed,
                title: 'Dismiss',
                message: 'The report is closed without action.',
                hintText: 'Why is this report being dismissed?',
              ),
      ),
      AppButton.outline(
        text: 'Action Taken',
        type: .success,
        size: .small,
        fullWidth: false,
        onPressed: isSaving
            ? null
            : () => _close(
                context,
                ref,
                UserReportStatus.actionTaken,
                title: 'Action Taken',
                message:
                    'This only records the outcome. To block an account, open '
                    'it with View.',
                hintText: 'What action was taken?',
              ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSaving = ref
        .watch(userReportReviewControllerProvider(report.id))
        .isLoading;
    final createdAt = report.createdAt?.toLocal();
    final booking = report.booking;
    final reportedUserId = report.reportedUserId;

    return AppDetailPage(
      actions: _actions(context, ref, isSaving),
      children: [
        AppDetailHeader(
          title: report.reason.label(),
          chips: [UserReportStatusChip(status: report.status)],
          meta: createdAt == null
              ? null
              : 'Reported ${createdAt.postDate} • ${createdAt.time12h}',
        ),
        _StatementSection(report: report),
        AppDetailColumns(
          first: _PartySection(
            title: 'Reported By',
            icon: Icons.person_outline_rounded,
            user: report.reporter,
          ),
          second: _PartySection(
            title: 'Reported Account',
            icon: Icons.flag_outlined,
            user: report.reported,
          ),
        ),
        if (booking != null) _BookingSection(booking: booking),
        _ChatSection(report: report),
        if (reportedUserId != null)
          _RelatedSection(reportId: report.id, userId: reportedUserId),
      ],
    );
  }
}

/// What the reporter wrote and what the admin noted.
class _StatementSection extends StatelessWidget {
  const _StatementSection({required this.report});

  final UserReportModel report;

  @override
  Widget build(BuildContext context) {
    final description = report.description ?? '';
    final note = report.adminNote ?? '';

    return AppDetailSection(
      title: 'Statement',
      icon: Icons.notes_outlined,
      child: Column(
        children: [
          AppDetailTile(
            label: "Reporter's details",
            value: description.isNotBlank ? description : 'No details given',
            icon: Icons.format_quote_rounded,
            showMore: true,
            maxLines: 4,
          ),
          if (note.isNotBlank)
            AppDetailTile(
              label: 'Admin note',
              value: note,
              icon: Icons.sticky_note_2_outlined,
              showMore: true,
              maxLines: 4,
            ),
        ],
      ),
    );
  }
}

class _PartySection extends ConsumerWidget {
  const _PartySection({
    required this.title,
    required this.icon,
    required this.user,
  });

  final String title;
  final IconData icon;
  final UserModel? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canOpen = ref.can(PermissionResource.users, PermissionAction.read);
    final account = user;
    final phone = (account?.phoneNumber ?? '').toE164(
      countryCode: account?.phoneCode ?? '',
    );

    return AppDetailSection(
      title: title,
      icon: icon,
      trailing: account == null || !canOpen
          ? null
          : AppDetailLink(
              label: 'View',
              icon: Icons.open_in_new_rounded,
              onPressed: () => UserDetailsScreen.showAsSidebar(
                context: context,
                userId: account.id,
              ),
            ),
      items: [
        (label: 'Name', value: account.reportName, icon: Icons.person_outline),
        (
          label: 'Role',
          value: account?.role.label(),
          icon: Icons.badge_outlined,
        ),
        (
          label: 'Account Status',
          value: account?.status.label(),
          icon: Icons.verified_user_outlined,
        ),
        (label: 'Email', value: account?.email, icon: Icons.email_outlined),
        (label: 'Phone', value: phone, icon: Icons.phone_outlined),
      ],
    );
  }
}

class _BookingSection extends ConsumerWidget {
  const _BookingSection({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canOpen = ref.can(PermissionResource.bookings, PermissionAction.read);
    final slots = [...booking.bookingSlots]
      ..sort((a, b) => a.startDate.compareTo(b.startDate));

    return AppDetailSection(
      title: 'Booking',
      subtitle: booking.bookingNumber,
      icon: Icons.calendar_month_outlined,
      trailing: Wrap(
        spacing: AppSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          BookingStatusChip(booking: booking),
          if (canOpen)
            AppDetailLink(
              label: 'View',
              icon: Icons.open_in_new_rounded,
              onPressed: () => BookingDetailsScreen.show(
                context: context,
                bookingId: booking.id,
              ),
            ),
        ],
      ),
      items: [
        (
          label: 'First Date',
          value: slots.firstOrNull?.dateRangeLabel,
          icon: Icons.event_outlined,
        ),
        (
          label: 'Assignment',
          value:
              '${booking.guardsLabel} • '
              '${booking.calculatedDuration.toStringAsFixed(1)} hrs',
          icon: Icons.shield_outlined,
        ),
        (
          label: 'Total Amount',
          value: booking.totalAmount.toUsdAmount,
          icon: Icons.payments_outlined,
        ),
        (label: 'Address', value: booking.address, icon: Icons.place_outlined),
      ],
    );
  }
}

/// The chat copied with the report, and the way to the live one.
class _ChatSection extends ConsumerWidget {
  const _ChatSection({required this.report});

  final UserReportModel report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = reportedMessagesProvider(report.id);
    final messages = ref.watch(provider);
    final count = messages.value?.length;

    return AppDetailSection(
      title: 'Chat When Reported',
      subtitle: count == null ? null : '$count message${count == 1 ? '' : 's'}',
      icon: Icons.chat_bubble_outline_rounded,
      trailing: report.bookingId == null
          ? null
          : AppDetailLink(
              label: 'Live Chat',
              icon: Icons.forum_outlined,
              onPressed: () => AppSidePanel.showDetails(
                context: context,
                title: 'Live Chat',
                body: ReportLiveChatPanel(report: report),
              ),
            ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: AppSpacing.xxxl * 10),
        child: SingleChildScrollView(
          child: ReportChatLoader(
            report: report,
            messages: messages,
            onRetry: () => ref.invalidate(provider),
            emptyText: 'There were no chat messages when this was reported.',
          ),
        ),
      ),
    );
  }
}

/// Other reports against the reported account; hidden when there are none.
class _RelatedSection extends ConsumerWidget {
  const _RelatedSection({required this.reportId, required this.userId});

  final String reportId;
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final related = ref
        .watch(relatedReportsProvider((userId: userId, excludeId: reportId)))
        .value;
    if (related == null || related.total == 0) return const SizedBox.shrink();

    return AppDetailSection(
      title: 'Other Reports Against This Account',
      subtitle: '${related.total}',
      icon: Icons.history_rounded,
      child: Column(
        children: [
          for (final report in related.data)
            AppDetailTile(
              label: [
                ?report.booking?.bookingNumber,
                ?report.createdAt?.toLocal().postDate,
              ].join(' • '),
              value: '${report.reason.label()} • ${report.status.label()}',
              icon: report.status.icon,
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => UserReportDetailsScreen.show(
                context: context,
                reportId: report.id,
              ),
            ),
        ],
      ),
    );
  }
}
