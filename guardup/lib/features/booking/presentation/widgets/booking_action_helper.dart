import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '/core/error/api_exception.dart';
import '/features/auth/auth.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/booking.extension.dart';
import '/features/chat/chat.dart';
import '/features/rating_and_reviews/rating_and_reviews.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '../../bloc/booking_action/booking_action_cubit.dart';
import '../../bloc/location_view_link/location_view_link_cubit.dart';
import '../../bloc/shared_location/shared_location_cubit.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/enums/shared_location_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_slot.model.dart';
import '../screens/booking_tracking.screen.dart';
import '../screens/company_guard_picker.screen.dart';
import '../screens/guard_booking.screen.dart';
import 'booking_summary_list.widget.dart';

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
      context.push(
        CompanyGuardPickerScreen.route,
        extra: CompanyGuardPickerArgs(company: booking.company),
      );
    } else if (booking.bodyguards?.isNotEmpty == true) {
      context.push(GuardBookingScreen.route, extra: booking.bodyguards!.first);
    }
  }

  /// Opens the rate & review popup. The rating goes to every guard of the
  /// booking (and its company). [onReviewed] runs after it was saved, so the
  /// screen can reload the booking.
  static Future<void> rateAndReview(
    BuildContext context,
    BookingModel booking, {
    required VoidCallback onReviewed,
  }) async {
    final review = await RateExperienceWidget.showDialog(
      context: context,
      booking: booking,
    );
    if (review == null || !context.mounted) return;
    AppSnackbar.success(context.l10n.reviewSubmitted);
    onReviewed();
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

  /// Customer tapped **Track Live Location** on a booking.
  ///
  /// `paused` and `rejected` send the request (→ `pending`; a rejection reason
  /// stays visible until approval); `pending` repeats the confirmation without
  /// writing; `approved` opens the live map.
  static void trackLocation(BuildContext context, BookingModel booking) {
    switch (booking.sharedLocationStatus) {
      case SharedLocationStatus.paused:
      case SharedLocationStatus.rejected:
        context.read<SharedLocationCubit>().request(booking.id);
      case SharedLocationStatus.pending:
        AppSnackbar.info(context.l10n.locationRequestSent);
      case SharedLocationStatus.approved:
        context.push(BookingTrackingScreen.routeFor(booking.id));
    }
  }

  /// Customer gets the booking's family link; the screen opens the share sheet.
  static void shareWithFamily(BuildContext context, BookingModel booking) =>
      context.read<LocationViewLinkCubit>().share(booking.id);

  /// Customer stops the family link, after a confirmation.
  static Future<void> stopFamilyLink(
    BuildContext context,
    BookingModel booking,
  ) async {
    final result = await AppPopup.show(
      context: context,
      title: context.l10n.familyLinkStopTitle,
      message: context.l10n.familyLinkStopMessage,
      icon: Icons.link_off_rounded,
      variant: PopupVariant.warning,
    );
    if (result?.action != PopupAction.confirm || !context.mounted) return;
    await context.read<LocationViewLinkCubit>().stop(booking.id);
  }

  /// Provider approves the customer's `pending` location request.
  ///
  /// A guard also needs GPS and background access, checked by the cubit; a
  /// company only flips the status.
  static void approveLocation(BuildContext context, BookingModel booking) {
    final auth = context.read<AuthBloc>().state;
    context.read<SharedLocationCubit>().approve(
      booking.id,
      guardUserId: auth.sessionRole == UserRole.guard ? auth.user?.id : null,
    );
  }

  /// Explains a refused location check and offers the settings that fix it.
  static Future<void> showLocationAccessNeeded(
    BuildContext context,
    ApiException error,
  ) async {
    final cubit = context.read<SharedLocationCubit>();
    final result = await AppPopup.show(
      context: context,
      title: context.l10n.locationAccessNeededTitle,
      message: error.message,
      icon: Icons.location_on_outlined,
      variant: PopupVariant.warning,
    );
    if (result?.action != PopupAction.confirm) return;
    if (error.type == ApiErrorType.serviceDisabled) {
      await cubit.openLocationSettings();
    } else {
      await cubit.openAppSettings();
    }
  }

  /// Provider pauses an `approved` location share.
  static void pauseLocation(BuildContext context, BookingModel booking) =>
      context.read<SharedLocationCubit>().pause(booking.id);

  /// Prompts for a required reason and rejects the location request.
  static Future<void> rejectLocation(
    BuildContext context,
    BookingModel booking,
  ) async {
    final result = await AppPopup.showReasonInput(
      context: context,
      title: context.l10n.rejectLocationTitle,
      message: context.l10n.rejectLocationMessage,
      hintText: context.l10n.rejectLocationReasonHint,
      confirmText: context.l10n.reject,
      validationMessage: context.l10n.rejectLocationReasonRequired,
      icon: Icons.location_off_outlined,
      variant: PopupVariant.danger,
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm ||
        reason == null ||
        reason.trim().isEmpty ||
        !context.mounted) {
      return;
    }
    await context.read<SharedLocationCubit>().reject(
      booking.id,
      reason: reason,
    );
  }

  /// Localized success snackbar for a completed location-sharing transition.
  static void showSharedLocationSuccessSnackbar(
    BuildContext context,
    SharedLocationStatus status,
  ) {
    switch (status) {
      case SharedLocationStatus.pending:
        AppSnackbar.success(context.l10n.locationRequestSent);
      case SharedLocationStatus.approved:
        AppSnackbar.success(context.l10n.locationRequestApprovedSuccess);
      case SharedLocationStatus.rejected:
        AppSnackbar.success(context.l10n.locationRequestRejectedSuccess);
      case SharedLocationStatus.paused:
        AppSnackbar.success(context.l10n.locationSharingPausedSuccess);
    }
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
      case BookingStatus.paymentPending:
      case BookingStatus.pending:
      case BookingStatus.completed:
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
    final result = <BookingSlotModel>[];

    for (final cs in conflictSlots) {
      final overlaps = targetSlots.isEmpty
          ? true
          : targetSlots.any((ts) {
              if (ts.bodyguardId == null || ts.bodyguardId != cs.bodyguardId) {
                return false;
              }
              return ts.startsAt.isBefore(cs.endsAt) &&
                  cs.startsAt.isBefore(ts.endsAt);
            });
      if (overlaps) result.add(cs);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return BookingSummaryList(
      bookings: conflicts,
      slotsOf: _conflictingSlots,
      titleOf: (conflict) {
        final customerName = conflict.customer?.name ?? '';
        return customerName.isNotEmpty
            ? '${conflict.bookingNumber} · $customerName'
            : conflict.bookingNumber;
      },
    );
  }
}
