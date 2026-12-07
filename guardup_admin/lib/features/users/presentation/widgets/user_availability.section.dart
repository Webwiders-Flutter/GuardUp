import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_layout.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/core/extensions/localization.extension.dart';
import '/features/users/data/enums/week_day.enum.dart';
import '/features/users/data/models/user_availability.model.dart';
import '/shared/widgets/sections/app_detail_section.dart';

/// Weekly working hours from `user_availabilities`, Monday → Sunday.
class UserAvailabilitySection extends StatelessWidget {
  const UserAvailabilitySection({super.key, required this.availabilities});

  /// Rows of an account or of a company-managed bodyguard.
  final List<UserAvailabilityModel>? availabilities;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rows = availabilities ?? const <UserAvailabilityModel>[];
    final hasSchedule = rows.isNotEmpty;
    final availableDays = rows.where((r) => r.isAvailable).length;

    return AppDetailSection(
      title: 'Weekly Availability',
      subtitle: hasSchedule ? '$availableDays of 7 days' : null,
      icon: Icons.event_available_outlined,
      child: !hasSchedule
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Text(
                'No weekly availability has been set yet.',
                style: context.textTheme.bodyMedium?.colour(
                  colors.onSurfaceSecondary,
                ),
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final columns =
                    constraints.maxWidth >= AppLayout.detailColumnsBreakpoint
                    ? WeekDay.values.length
                    : 4;
                final width =
                    (constraints.maxWidth - AppSpacing.sm * (columns - 1)) /
                    columns;
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final day in WeekDay.values)
                      SizedBox(
                        width: width,
                        child: _DayTile(
                          day: day,
                          row: rows
                              .where((r) => r.dayOfWeek == day)
                              .firstOrNull,
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

/// One day of the week: its hours, highlighted when available.
class _DayTile extends StatelessWidget {
  const _DayTile({required this.day, this.row});

  final WeekDay day;

  /// Null when the user has not set this day.
  final UserAvailabilityModel? row;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isAvailable = row?.isAvailable == true;
    final colour = isAvailable ? colors.onSurface : colors.onSurfaceSecondary;
    final (first, second) = row == null
        ? ('Not set', '')
        : isAvailable
        ? (row!.fromTime, row!.toTime)
        : ('Off', '');

    return QuickContainer(
      px: AppSpacing.xs,
      py: AppSpacing.sm,
      radius: AppRadius.md,
      color: isAvailable
          ? colors.primary.withValues(alpha: 0.1)
          : colors.backgroundLight,
      border: Border.all(
        color: isAvailable
            ? colors.primary.withValues(alpha: 0.35)
            : colors.borderLight,
      ),
      child: Column(
        spacing: AppSpacing.xs,
        children: [
          Text(
            day.label(context.l10n).substring(0, 3),
            style: context.textTheme.labelMedium?.bold().colour(
              isAvailable ? colors.primary : colors.onSurfaceSecondary,
            ),
          ),
          // Both lines are always there, so every tile has the same height.
          for (final text in [first, second])
            Text(
              text,
              style: context.textTheme.bodySmall?.colour(colour),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
    );
  }
}
