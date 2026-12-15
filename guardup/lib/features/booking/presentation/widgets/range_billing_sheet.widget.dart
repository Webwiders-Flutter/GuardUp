import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '../../data/models/billing_window.model.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_slot.model.dart';
import '/core/extensions/booking.extension.dart';

/// One guard of a booking: who, at what rate and the working windows charged.
typedef RangeBillingEntry = ({
  String name,
  double rate,
  List<BillingWindow> windows,
});

/// The stored calculation of [booking]: one entry per guard whose slot has
/// [BillingWindow]s, `null` for a booking made before they were stored.
({DateTime start, DateTime end, List<RangeBillingEntry> entries})? billingOf(
  BookingModel booking,
) {
  final slots = [
    for (final slot in booking.slots ?? const <BookingSlotModel>[])
      if (slot.bodyguardId != null && slot.billingWindows.isNotEmpty) slot,
  ];
  if (slots.isEmpty) return null;

  String nameOf(String id) =>
      booking.bodyguards?.where((g) => g.id == id).firstOrNull?.name ?? '';
  double rateOf(String id) {
    final index = booking.bodyguardIds.indexOf(id);
    return index >= 0 && index < booking.hourlyRates.length
        ? booking.hourlyRates[index]
        : 0;
  }

  return (
    start: slots.map((s) => s.startsAt).reduce((a, b) => a.isBefore(b) ? a : b),
    end: slots.map((s) => s.endsAt).reduce((a, b) => a.isAfter(b) ? a : b),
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

/// The ⓘ next to the operative cost: opens how it is calculated, per guard
/// and per working window, in the same popup style as the busy-guard warning.
class RangeBillingInfoButton extends StatelessWidget {
  const RangeBillingInfoButton({
    super.key,
    required this.start,
    required this.end,
    required this.entries,
  });

  final DateTime start;
  final DateTime end;
  final List<RangeBillingEntry> entries;

  @override
  Widget build(BuildContext context) {
    return InkResponse(
      onTap: () => AppPopup.show(
        context: context,
        title: context.l10n.howCalculated,
        message:
            '${start.formattedDateTime} - ${end.formattedDateTime}\n'
            '${context.l10n.billingFromAvailability}',
        icon: Icons.calculate_rounded,
        variant: PopupVariant.info,
        extraContent: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.4,
          ),
          child: SingleChildScrollView(child: _Breakdown(entries: entries)),
        ),
        buttons: [
          AppButton(
            text: context.l10n.close,
            size: ButtonSize.normal,
            onPressed: () => context.pop(),
          ),
        ],
      ),
      child: Tooltip(
        message: context.l10n.howCalculated,
        child: Padding(
          padding: AppSpacing.xs.allPadding,
          child: Icon(
            Icons.info_outline_rounded,
            size: AppSizes.iconSm,
            color: context.colors.primary,
          ),
        ),
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.entries});

  final List<RangeBillingEntry> entries;

  String _worked(BuildContext context, int minutes) =>
      context.l10n.durationHoursMinutes(minutes ~/ 60, minutes % 60);

  @override
  Widget build(BuildContext context) {
    final muted = context.textTheme.bodySmall?.colour(
      context.colors.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in entries) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  entry.name,
                  style: context.textTheme.titleSmall?.bold().colour(
                    context.colors.onSurface,
                  ),
                ),
              ),
              Text(
                (entry.rate * entry.windows.billedHours).toUsd,
                style: context.textTheme.titleSmall?.bold().colour(
                  context.colors.primary,
                ),
              ),
            ],
          ),
          AppSpacing.xs.h,
          if (entry.windows.isEmpty)
            Text(context.l10n.noAvailableHoursInRange, style: muted)
          else
            for (final window in entry.windows) ...[
              QuickContainer(
                p: AppSpacing.md,
                radius: AppRadius.md,
                color: context.colors.primary.withValues(alpha: 0.08),
                borderColor: context.colors.primary.withValues(alpha: 0.35),
                borderWidth: 1,
                child: Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: AppSizes.iconSm,
                      color: context.colors.primary,
                    ),
                    AppSpacing.sm.w,
                    Expanded(
                      child: Text(
                        _windowLabel(window),
                        style: context.textTheme.bodySmall?.semiBold().colour(
                          context.colors.onSurface,
                        ),
                      ),
                    ),
                    Text(
                      _worked(context, window.minutes),
                      style: context.textTheme.bodySmall?.semiBold().colour(
                        context.colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              AppSpacing.sm.h,
            ],
          if (entry.windows.isRounded)
            Padding(
              padding: AppSpacing.xs.bPadding,
              child: Text(
                context.l10n.roundedUpToWholeHour(
                  _worked(context, entry.windows.minutes),
                  entry.windows.billedHours,
                ),
                style: muted,
              ),
            ),
          Text(
            context.l10n.hoursTimesRate(
              entry.windows.billedHours,
              entry.rate.toUsd,
            ),
            style: muted,
          ),
          AppSpacing.md.h,
        ],
      ],
    );
  }

  /// `Mon, Dec 15, 9:00 AM – 5:00 PM`, with the end's day when it differs.
  static String _windowLabel(BillingWindow window) {
    final end = _sameDay(window.start, window.end)
        ? window.end.time12h
        : '${window.end.shortDayMonth}, ${window.end.time12h}';
    return '${window.start.shortDayMonth}, ${window.start.time12h} – $end';
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
