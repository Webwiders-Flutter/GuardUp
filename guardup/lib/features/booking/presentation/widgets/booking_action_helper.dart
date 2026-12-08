import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/extensions/booking.extension.dart';
import '/features/chat/chat.dart';
import '/features/rating_and_reviews/rating_and_reviews.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '../../bloc/booking_action/booking_action_cubit.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_slot.model.dart';
import '../screens/booking_detail.screen.dart';
import '../screens/company_booking.screen.dart';
import '../screens/guard_booking.screen.dart';

/// Shared UI action handlers for booking cards and booking detail screens.
abstract final class BookingActionHelper {
  /// Prompts for confirmation and accepts a pending booking.
  ///
  /// Checks for other `PENDING` bookings sharing any guard and overlapping slot;
  /// when conflicts exist, lists them and warns that accepting will reject them.
  static Future<void> acceptBooking(
    BuildContext context,
    BookingModel booking,
  ) async {
    final cubit = context.read<BookingActionCubit>();
    final List<BookingModel> conflicts;
    try {
      conflicts = await cubit.getConflictingPendingBookings(booking.id);
    } on ApiException catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context.apiErrorText(e));
      }
      return;
    }
    if (!context.mounted) return;

    final result = conflicts.isEmpty
        ? await AppPopup.show(
            context: context,
            title: context.l10n.acceptBookingConfirmTitle,
            message: context.l10n.acceptBookingConfirmMessage,
            icon: Icons.check_circle_outline_rounded,
            variant: PopupVariant.success,
          )
        : await AppPopup.show(
            context: context,
            title: context.l10n.acceptBookingConflictTitle,
            message: context.l10n.acceptBookingConflictMessage,
            icon: Icons.warning_amber_rounded,
            variant: PopupVariant.warning,
            extraContent: _ConflictingBookingsList(
              target: booking,
              conflicts: conflicts,
            ),
          );
    if (result?.action != PopupAction.confirm || !context.mounted) return;

    await cubit.updateStatus(
      bookingId: booking.id,
      status: BookingStatus.confirmed,
    );
  }

  /// Prompts for a required rejection reason and rejects a pending booking.
  static Future<void> rejectBooking(
    BuildContext context,
    BookingModel booking,
  ) async {
    final result = await AppPopup.showReasonInput(
      context: context,
      title: context.l10n.rejectBookingTitle,
      message: context.l10n.rejectBookingMessage,
      hintText: context.l10n.rejectBookingReasonHint,
      confirmText: context.l10n.reject,
      validationMessage: context.l10n.rejectBookingReasonRequired,
      icon: Icons.cancel_outlined,
      variant: PopupVariant.danger,
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm ||
        reason == null ||
        reason.isEmpty ||
        !context.mounted) {
      return;
    }

    await context.read<BookingActionCubit>().updateStatus(
      bookingId: booking.id,
      status: BookingStatus.rejected,
      rejectionReason: reason,
    );
  }

  /// Prompts for a required cancellation reason and cancels a booking.
  static Future<void> cancelBooking(
    BuildContext context,
    BookingModel booking, {
    String? currentUserId,
  }) async {
    final result = await AppPopup.showReasonInput(
      context: context,
      title: context.l10n.cancelBookingTitle,
      message: context.l10n.cancelBookingMessage,
      hintText: context.l10n.cancelBookingReasonHint,
      confirmText: context.l10n.cancelRequest,
      validationMessage: context.l10n.cancelBookingReasonRequired,
      icon: Icons.event_busy_rounded,
      variant: PopupVariant.danger,
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm ||
        reason == null ||
        reason.isEmpty ||
        !context.mounted) {
      return;
    }

    await context.read<BookingActionCubit>().updateStatus(
      bookingId: booking.id,
      status: BookingStatus.cancelled,
      cancellationReason: reason,
      cancelledBy: currentUserId,
    );
  }

  /// Opens the booking flow again for the same company or primary bodyguard.
  static void bookAgain(BuildContext context, BookingModel booking) {
    if (booking.company != null) {
      context.push(CompanyBookingScreen.route, extra: booking.company);
    } else if (booking.bodyguards?.isNotEmpty == true) {
      context.push(GuardBookingScreen.route, extra: booking.bodyguards!.first);
    }
  }

  /// Opens the rate & review dialog for the booking's primary bodyguard.
  static void rateAndReview(BuildContext context, BookingModel booking) {
    RateExperienceWidget.showDialog(
      context: context,
      booking: booking,
      bodyguard: booking.bodyguards?.firstOrNull,
    );
  }

  /// Opens chat for the booking.
  static void openChat(BuildContext context, BookingModel booking) {
    final request = booking.conversationRequest;
    if (request == null) {
      AppSnackbar.error(context.l10n.chatUnavailable);
      return;
    }
    context.push(ChatScreen.route, extra: ChatArgs.reference(request));
  }

  /// Shows live location tracking feedback.
  static void trackLiveLocation(BuildContext context) {
    AppSnackbar.info(context.l10n.liveTrackingComingSoon);
  }

  /// Shows live location sharing feedback.
  static void shareLocation(BuildContext context) {
    AppSnackbar.info(context.l10n.liveSharingComingSoon);
  }

  /// Shows a localized success snackbar for a completed status transition.
  static void showStatusSuccessSnackbar(
    BuildContext context,
    BookingStatus status,
  ) {
    switch (status) {
      case BookingStatus.confirmed:
        AppSnackbar.success(context.l10n.bookingAcceptedSuccess);
      case BookingStatus.rejected:
        AppSnackbar.success(context.l10n.bookingRejectedSuccess);
      case BookingStatus.cancelled:
        AppSnackbar.success(context.l10n.bookingCancelledSuccess);
      case BookingStatus.pending:
      case BookingStatus.expired:
        break;
    }
  }
}

class _ConflictingBookingsList extends StatelessWidget {
  const _ConflictingBookingsList({
    required this.target,
    required this.conflicts,
  });

  final BookingModel target;
  final List<BookingModel> conflicts;

  List<BookingSlotModel> _conflictingSlots(BookingModel conflict) {
    final targetSlots = target.slots ?? const <BookingSlotModel>[];
    final conflictSlots = conflict.slots ?? const <BookingSlotModel>[];
    final seen = <String>{};
    final result = <BookingSlotModel>[];

    for (final cs in conflictSlots) {
      final overlaps = targetSlots.isEmpty
          ? true
          : targetSlots.any((ts) {
              if (ts.bodyguardId == null ||
                  cs.bodyguardId == null ||
                  ts.bodyguardId != cs.bodyguardId) {
                return false;
              }
              final csStart = DateTime(
                cs.startDate.year,
                cs.startDate.month,
                cs.startDate.day,
              );
              final csEnd = DateTime(
                cs.endDate.year,
                cs.endDate.month,
                cs.endDate.day,
              );
              final tsStart = DateTime(
                ts.startDate.year,
                ts.startDate.month,
                ts.startDate.day,
              );
              final tsEnd = DateTime(
                ts.endDate.year,
                ts.endDate.month,
                ts.endDate.day,
              );
              if (csStart.isAfter(tsEnd) || csEnd.isBefore(tsStart)) {
                return false;
              }
              final csStartMin = cs.startTime.hour * 60 + cs.startTime.minute;
              final csEndMin = cs.endTime.hour * 60 + cs.endTime.minute;
              final tsStartMin = ts.startTime.hour * 60 + ts.startTime.minute;
              final tsEndMin = ts.endTime.hour * 60 + ts.endTime.minute;
              return csStartMin < tsEndMin && csEndMin > tsStartMin;
            });

      if (!overlaps) continue;
      final key =
          '${cs.startDate.year}-${cs.startDate.month}-${cs.startDate.day}|'
          '${cs.startTime.hour}:${cs.startTime.minute}|'
          '${cs.endTime.hour}:${cs.endTime.minute}';
      if (seen.add(key)) {
        result.add(cs);
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 220),
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: conflicts.length,
        separatorBuilder: (_, _) => AppSpacing.sm.h,
        itemBuilder: (context, index) {
          final conflict = conflicts[index];
          final slots = _conflictingSlots(conflict);
          final customerName = conflict.customer?.name ?? '';
          final title = customerName.isNotEmpty
              ? '${conflict.bookingNumber} · $customerName'
              : conflict.bookingNumber;

          return QuickContainer(
            px: AppSpacing.md,
            py: AppSpacing.sm,
            radius: AppRadius.md,
            color: context.colors.surfaceContainer,
            borderColor: context.colors.outlineVariant,
            borderWidth: 1,
            onTap: () {
              final router = GoRouter.of(context);
              if (context.canPop()) {
                context.pop(
                  const PopupResult<dynamic>(action: PopupAction.dismiss),
                );
              }
              router.push(BookingDetailScreen.routeFor(conflict.id));
            },
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.labelMedium?.semiBold().colour(
                          context.colors.onSurface,
                        ),
                      ),
                      for (final slot in slots) ...[
                        AppSpacing.xxs.h,
                        Text(
                          '${slot.startDate.shortDayMonth} · '
                          '${slot.startTime.format(context)} – '
                          '${slot.endTime.format(context)}',
                          style: context.textTheme.bodySmall?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                AppSpacing.xs.w,
                Icon(
                  Icons.chevron_right_rounded,
                  color: context.colors.onSurfaceVariant,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
