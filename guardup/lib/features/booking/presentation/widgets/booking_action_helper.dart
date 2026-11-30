import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '/core/extensions/localization.extension.dart';
import '/features/chat/chat.dart';
import '/features/rating_and_reviews/rating_and_reviews.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '../../bloc/booking_action/booking_action_cubit.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../screens/company_booking.screen.dart';
import '../screens/guard_booking.screen.dart';

/// Shared UI action handlers for booking cards and booking detail screens.
abstract final class BookingActionHelper {
  /// Prompts for confirmation and accepts a pending booking.
  static Future<void> acceptBooking(
    BuildContext context,
    BookingModel booking,
  ) async {
    final result = await AppPopup.show(
      context: context,
      title: context.l10n.acceptBookingConfirmTitle,
      message: context.l10n.acceptBookingConfirmMessage,
      icon: Icons.check_circle_outline_rounded,
      variant: PopupVariant.success,
    );
    if (result?.action != PopupAction.confirm || !context.mounted) return;

    await context.read<BookingActionCubit>().updateStatus(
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
  static void openChat(BuildContext context) {
    context.push(ChatScreen.route);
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
        break;
    }
  }
}
