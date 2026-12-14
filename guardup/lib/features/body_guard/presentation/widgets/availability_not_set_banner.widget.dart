import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/settings/settings.dart';

/// Asks the guard, or their company, to set the weekly availability and says
/// which hours apply until then.
class AvailabilityNotSetBanner extends StatelessWidget {
  const AvailabilityNotSetBanner({super.key, this.onTap, this.guardName});

  /// Opens the availability form.
  final VoidCallback? onTap;

  /// Set for a company looking at its guard; `null` when the guard reads it.
  final String? guardName;

  @override
  Widget build(BuildContext context) {
    final (startHour, endHour) = context.select<AdminSettingsCubit, (int, int)>(
      (c) => (c.settings.defaultStartHour, c.settings.defaultEndHour),
    );
    final from = DateTime(2000, 1, 1, startHour).time12h;
    final to = DateTime(2000, 1, 1, endHour).time12h;
    final color = context.colors.warning;

    return QuickContainer(
      onTap: onTap,
      radius: AppRadius.md,
      color: context.colors.warningContainer,
      borderColor: color.withValues(alpha: 0.4),
      borderWidth: 1,
      px: AppSpacing.md,
      py: AppSpacing.sm,
      child: Row(
        children: [
          Icon(
            Icons.edit_calendar_rounded,
            size: AppSizes.iconMd,
            color: color,
          ),
          AppSpacing.sm.w,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  guardName == null
                      ? context.l10n.setYourAvailability
                      : context.l10n.availabilityNotSet,
                  style: context.textTheme.labelMedium?.bold().colour(
                    context.colors.onSurface,
                  ),
                ),
                AppSpacing.xxs.h,
                Text(
                  context.l10n.defaultHoursApply(from, to),
                  style: context.textTheme.labelSmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null)
            Icon(
              Icons.chevron_right_rounded,
              color: context.colors.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}
