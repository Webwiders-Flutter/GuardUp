import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';

/// Gold "Featured" pill for bodyguards an admin highlighted
/// (`BodyGuardModel.isFeatured`).
class FeaturedBadge extends StatelessWidget {
  const FeaturedBadge({super.key, this.compact = false});

  /// Smaller variant for dense list cards.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return QuickContainer(
      px: compact ? AppSpacing.xs : AppSpacing.sm,
      py: compact ? AppSpacing.xxs : AppSpacing.xs,
      borderRadius: AppRadius.full.toBorderRadius,
      gradient: colors.primaryGradient,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.workspace_premium_rounded,
            size: compact ? AppSizes.iconXxs : AppSizes.iconXs,
            color: colors.onPrimary,
          ),
          AppSpacing.xxs.w,
          Text(
            context.l10n.featured,
            style:
                (compact
                        ? context.textTheme.labelSmall
                        : context.textTheme.labelMedium)
                    ?.semiBold()
                    .colour(colors.onPrimary),
          ),
        ],
      ),
    );
  }
}
