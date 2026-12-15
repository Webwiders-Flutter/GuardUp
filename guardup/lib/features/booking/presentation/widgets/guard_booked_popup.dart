import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/booking.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '../../data/models/booking_slot.model.dart';

/// Tells the customer which guards already have a confirmed booking during
/// their dates. [booked] maps a guard's name to the bookings in the way.
Future<void> showGuardBookedPopup(
  BuildContext context, {
  required Map<String, List<BookingSlotModel>> booked,
}) async {
  await AppPopup.show(
    context: context,
    title: context.l10n.guardNotAvailable,
    message: context.l10n.guardsAlreadyBookedMessage,
    icon: Icons.event_busy_rounded,
    variant: PopupVariant.warning,
    extraContent: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.4,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final MapEntry(key: name, value: slots) in booked.entries) ...[
              Text(
                name,
                style: context.textTheme.titleSmall?.bold().colour(
                  context.colors.onSurface,
                ),
              ),
              AppSpacing.xs.h,
              for (final slot in slots) ...[
                QuickContainer(
                  p: AppSpacing.md,
                  radius: AppRadius.md,
                  color: context.colors.error.withValues(alpha: 0.08),
                  borderColor: context.colors.error.withValues(alpha: 0.35),
                  borderWidth: 1,
                  child: Row(
                    children: [
                      Icon(
                        Icons.lock_clock_rounded,
                        size: AppSizes.iconSm,
                        color: context.colors.error,
                      ),
                      AppSpacing.sm.w,
                      Expanded(
                        child: Text(
                          '${slot.startsAt.formattedDateTime}\n'
                          '${slot.endsAt.formattedDateTime}',
                          style: context.textTheme.bodySmall?.semiBold().colour(
                            context.colors.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                AppSpacing.sm.h,
              ],
            ],
          ],
        ),
      ),
    ),
    buttons: [
      AppButton(
        text: context.l10n.changeDates,
        size: ButtonSize.normal,
        onPressed: () => context.pop(),
      ),
    ],
  );
}
