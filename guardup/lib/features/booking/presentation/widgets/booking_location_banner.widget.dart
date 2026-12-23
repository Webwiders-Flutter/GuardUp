import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/booking.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/buttons/app_button.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';

/// Compact live-location strip for a booking card or detail screen.
///
/// Customer: a `pending` request, the last `rejected` one (with its reason), or
/// the family link once sharing is `approved` (share / stop). An existing link
/// can still be stopped while sharing is paused.
/// Provider: a `pending` request (approve / reject) or an `approved` share
/// (pause). Each action names what it acts on, so it is not mistaken for the
/// booking's own accept / reject.
class BookingLocationBanner extends StatelessWidget {
  const BookingLocationBanner({
    super.key,
    required this.booking,
    required this.isCustomer,
    this.onApprove,
    this.onReject,
    this.onPause,
    this.onShareWithFamily,
    this.onStopFamilyLink,
    this.isLoading = false,
  });

  final BookingModel booking;
  final bool isCustomer;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onPause;
  final VoidCallback? onShareWithFamily;
  final VoidCallback? onStopFamilyLink;
  final bool isLoading;

  /// Whether [booking] has anything to show to this side.
  static bool isVisible(BookingModel booking, {required bool isCustomer}) {
    if (booking.status != BookingStatus.confirmed || booking.isCompleted) {
      return false;
    }
    final status = booking.sharedLocationStatus;
    return isCustomer
        ? (!status.isPaused || booking.locationViewToken != null)
        : (status.isPending || status.isApproved);
  }

  @override
  Widget build(BuildContext context) {
    if (!isVisible(booking, isCustomer: isCustomer)) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final status = booking.sharedLocationStatus;
    final reason = booking.shareLocationReason;
    final isRejected = isCustomer && status.isRejected;
    final hasFamilyLink = booking.locationViewToken != null;
    final color = isRejected ? context.colors.error : context.colors.primary;

    final String title;
    String? subtitle;
    final IconData icon;
    if (isCustomer && (status.isApproved || status.isPaused)) {
      title = l10n.familyLinkTitle;
      subtitle = hasFamilyLink
          ? l10n.familyLinkActiveMessage
          : l10n.familyLinkMessage;
      icon = Icons.family_restroom_rounded;
    } else if (isCustomer) {
      title = isRejected
          ? l10n.locationRequestRejectedTitle
          : l10n.locationRequestPendingTitle;
      icon = isRejected ? Icons.location_off_outlined : Icons.hourglass_top;
      subtitle = reason != null && reason.isNotEmpty
          ? reason
          : (isRejected ? null : l10n.locationRequestPendingMessage);
    } else if (status.isPending) {
      title = l10n.locationRequestedTitle;
      subtitle = l10n.locationRequestedMessage;
      icon = Icons.my_location_rounded;
    } else {
      title = l10n.locationSharingActiveTitle;
      subtitle = l10n.locationSharingActiveMessage;
      icon = Icons.share_location_rounded;
    }

    final actions = <Widget>[
      if (isCustomer && hasFamilyLink)
        AppButton(
          text: l10n.familyLinkStop,
          type: ButtonType.secondaryOff,
          size: ButtonSize.small,
          isFlexible: true,
          isLoading: isLoading,
          onPressed: onStopFamilyLink,
        ),
      if (isCustomer && status.isApproved)
        AppButton(
          text: l10n.familyLinkShare,
          type: ButtonType.primary,
          size: ButtonSize.small,
          isFlexible: true,
          isLoading: isLoading,
          onPressed: onShareWithFamily,
        ),
      if (!isCustomer && status.isPending) ...[
        AppButton(
          text: l10n.rejectLocation,
          type: ButtonType.danger,
          size: ButtonSize.small,
          isFlexible: true,
          isLoading: isLoading,
          onPressed: onReject,
        ),
        AppButton(
          text: l10n.approveLocation,
          type: ButtonType.primary,
          size: ButtonSize.small,
          isFlexible: true,
          isLoading: isLoading,
          onPressed: onApprove,
        ),
      ],
      if (!isCustomer && status.isApproved)
        AppButton(
          text: l10n.pauseLocationSharing,
          type: ButtonType.secondaryOff,
          size: ButtonSize.small,
          isFlexible: true,
          isLoading: isLoading,
          onPressed: onPause,
        ),
    ];

    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.sm,
      radius: AppRadius.lg,
      color: color.withValues(alpha: 0.08),
      borderColor: color.withValues(alpha: 0.4),
      borderWidth: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: AppSizes.iconSm, color: color),
              AppSpacing.sm.w,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.textTheme.labelMedium?.bold().colour(
                        color,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: context.textTheme.bodySmall?.colour(
                          context.colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (actions.isNotEmpty) ...[
            AppSpacing.sm.h,
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: actions,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
