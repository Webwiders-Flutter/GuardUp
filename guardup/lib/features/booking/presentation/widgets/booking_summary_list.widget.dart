import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_slot.model.dart';
import '../screens/booking_detail.screen.dart';

/// Compact list of the bookings a popup is about to affect. Tapping one closes
/// the popup and opens it.
class BookingSummaryList extends StatelessWidget {
  const BookingSummaryList({
    super.key,
    required this.bookings,
    required this.titleOf,
    required this.slotsOf,
  });

  final List<BookingModel> bookings;
  final String Function(BookingModel booking) titleOf;

  /// The slots to show under a booking.
  final List<BookingSlotModel> Function(BookingModel booking) slotsOf;

  /// One entry per date and time, however many guards share it.
  List<BookingSlotModel> _unique(List<BookingSlotModel> slots) {
    final seen = <String>{};
    return [
      for (final slot in slots)
        if (seen.add(
          '${slot.startDate.year}-${slot.startDate.month}-${slot.startDate.day}|'
          '${slot.startTime.hour}:${slot.startTime.minute}|'
          '${slot.endTime.hour}:${slot.endTime.minute}',
        ))
          slot,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 220),
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: bookings.length,
        separatorBuilder: (_, _) => AppSpacing.sm.h,
        itemBuilder: (context, index) {
          final booking = bookings[index];
          final slots = _unique(slotsOf(booking));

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
              router.push(BookingDetailScreen.routeFor(booking.id));
            },
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        titleOf(booking),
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
                          '${slot.endDate != slot.startDate ? '${slot.endDate.shortDayMonth}, ' : ''}'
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
