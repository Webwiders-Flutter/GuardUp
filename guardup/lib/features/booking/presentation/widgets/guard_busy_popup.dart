import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/utils/booking_coverage.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '../../data/models/booking_period.model.dart';

enum _Reason { booked, hours, dayOff }

/// Days that fail for the same reason at the same times.
typedef _Group = ({_Reason reason, String? time, List<DateTime> dates});

/// Tells the customer which days cannot be booked and why. [problems] maps a
/// guard's name to their days.
Future<void> showGuardBusyPopup(
  BuildContext context, {
  required BookingPeriod period,
  required Map<String, List<ShiftProblem>> problems,
}) async {
  final failedDays = {
    for (final days in problems.values)
      for (final problem in days) problem.shift.date,
  }.length;

  await AppPopup.show(
    context: context,
    title: context.l10n.guardNotAvailable,
    message: context.l10n.daysCannotBeBooked(failedDays, period.dayCount),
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
            for (final MapEntry(key: name, value: days)
                in problems.entries) ...[
              Text(
                name,
                style: context.textTheme.titleSmall?.bold().colour(
                  context.colors.onSurface,
                ),
              ),
              AppSpacing.xs.h,
              for (final group in _groups(context, days)) ...[
                _GroupCard(group: group),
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

List<_Group> _groups(BuildContext context, List<ShiftProblem> problems) {
  final groups = <(_Reason, String?), List<DateTime>>{};
  for (final problem in problems) {
    final booked = problem.booked;
    final (_Reason, String?) key;
    if (booked != null) {
      key = (
        _Reason.booked,
        '${booked.startTime.format(context)} – '
            '${booked.endTime.format(context)}',
      );
    } else if (problem.isDayOff) {
      key = (_Reason.dayOff, null);
    } else {
      key = (
        _Reason.hours,
        problem.gaps
            .map((gap) => '${gap.start.time12h} – ${gap.end.time12h}')
            .join('\n'),
      );
    }
    final dates = groups.putIfAbsent(key, () => []);
    if (!dates.contains(problem.shift.date)) dates.add(problem.shift.date);
  }
  return [
    for (final MapEntry(key: (reason, time), value: dates) in groups.entries)
      (reason: reason, time: time, dates: dates),
  ];
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});

  final _Group group;

  @override
  Widget build(BuildContext context) {
    final (color, icon, title) = switch (group.reason) {
      _Reason.booked => (
        context.colors.error,
        Icons.lock_clock_rounded,
        context.l10n.alreadyBooked,
      ),
      _Reason.hours => (
        context.colors.warning,
        Icons.schedule_rounded,
        context.l10n.notAvailableAtThisTime,
      ),
      _Reason.dayOff => (
        context.colors.onSurfaceVariant,
        Icons.event_busy_rounded,
        context.l10n.dayOff,
      ),
    };
    final time = group.time;

    return QuickContainer(
      p: AppSpacing.md,
      radius: AppRadius.md,
      color: color.withValues(alpha: 0.08),
      borderColor: color.withValues(alpha: 0.35),
      borderWidth: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: AppSizes.iconSm, color: color),
              AppSpacing.xs.w,
              Expanded(
                child: Text(
                  title,
                  style: context.textTheme.labelMedium?.bold().colour(color),
                ),
              ),
            ],
          ),
          if (time != null) ...[
            AppSpacing.xs.h,
            Text(
              time,
              style: context.textTheme.titleSmall?.bold().colour(
                context.colors.onSurface,
              ),
            ),
          ],
          AppSpacing.sm.h,
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final date in group.dates)
                QuickContainer(
                  px: AppSpacing.sm,
                  py: AppSpacing.xxs,
                  radius: AppRadius.sm,
                  color: context.colors.surface,
                  child: Text(
                    date.shortDayMonth,
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.onSurface,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
