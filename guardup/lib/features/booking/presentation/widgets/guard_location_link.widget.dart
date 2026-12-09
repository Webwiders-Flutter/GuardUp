import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '/shared/widgets/buttons/app_button.dart';
import '../../bloc/location_share_link/location_share_link_cubit.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';

/// Company side, under a guard of the booking: the **Share location link**
/// button and when the guard last sent a position.
///
/// Only for a company-managed guard (no account, so the guard opens the link
/// in a browser) whose location sharing is approved on a booking that has not
/// ended. Nothing is built otherwise.
class GuardLocationLink extends StatelessWidget {
  const GuardLocationLink({
    super.key,
    required this.booking,
    required this.guard,
  });

  final BookingModel booking;
  final BodyGuardModel guard;

  /// The guard's share row when a link can be sent for it.
  static bool canShare(BookingModel booking, BodyGuardModel guard) {
    if (guard.userId != null ||
        booking.status != BookingStatus.confirmed ||
        booking.isCompleted) {
      return false;
    }
    final now = DateTime.now();
    return (booking.locationShares ?? const []).any(
      (share) =>
          share.bodyguardId == guard.id &&
          share.status.isApproved &&
          share.expiresAt.isAfter(now),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!canShare(booking, guard)) return const SizedBox.shrink();

    final share = booking.locationShares!.firstWhere(
      (s) => s.bodyguardId == guard.id,
    );
    final updated = share.positionUpdatedAt;
    final isLoading = context.select<LocationShareLinkCubit, bool>(
      (cubit) => cubit.state.isLoading,
    );

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        children: [
          Icon(
            updated == null
                ? Icons.hourglass_empty_rounded
                : Icons.my_location_rounded,
            size: AppSizes.iconXs,
            color: context.colors.primary,
          ),
          AppSpacing.xs.w,
          Expanded(
            child: Text(
              updated == null
                  ? context.l10n.guardLocationWaiting
                  : context.l10n.guardLocationSharedAgo(updated.timeAgo),
              style: context.textTheme.labelSmall?.colour(
                context.colors.onSurfaceVariant,
              ),
            ),
          ),
          AppSpacing.sm.w,
          AppButton(
            text: context.l10n.shareLocationLink,
            type: ButtonType.text,
            foregroundColor: context.colors.primary,
            size: ButtonSize.small,
            isFlexible: true,
            isLoading: isLoading,
            onPressed: () => context.read<LocationShareLinkCubit>().create(
              bookingId: booking.id,
              bodyguardId: guard.id,
            ),
          ),
        ],
      ),
    );
  }
}
