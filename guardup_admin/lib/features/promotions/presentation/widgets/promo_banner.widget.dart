import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/buttons/app_button.dart';

/// An ad as customers see it. Keep the look in step with `PromoBanner` of the
/// mobile app. Fills the space its parent gives it.
class PromoBanner extends StatelessWidget {
  const PromoBanner({
    super.key,
    required this.image,
    required this.title,
    this.description,
    this.companyName,
    this.onBookNow,
  });

  /// Fills the banner behind the text.
  final Widget image;
  final String title;
  final String? description;
  final String? companyName;

  /// Also runs when the banner itself is tapped. `null` hides the button.
  final VoidCallback? onBookNow;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final description = this.description?.trim() ?? '';
    final companyName = this.companyName;

    return GestureDetector(
      onTap: onBookNow,
      child: ClipRRect(
        borderRadius: AppRadius.lgRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            // Keeps the text readable on any photo.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    colors.mediaScrim.withValues(alpha: 0.94),
                    colors.mediaScrim.withValues(alpha: 0.7),
                    colors.mediaScrim.withValues(alpha: 0.15),
                  ],
                  stops: const [0, 0.55, 1],
                ),
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.35),
                ),
                borderRadius: AppRadius.lgRadius,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _EliteBadge(),
                  const Spacer(),
                  Text(
                    title,
                    maxLines: description.isEmpty ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleMedium?.bold().colour(
                      colors.onMedia,
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    AppSpacing.xs.h,
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.colour(
                        colors.onMedia.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                  AppSpacing.md.h,
                  Row(
                    children: [
                      if (onBookNow != null) ...[
                        AppButton(
                          text: 'Book Now',
                          size: ButtonSize.small,
                          fullWidth: false,
                          onPressed: onBookNow,
                          trailing: const Icon(
                            Icons.arrow_forward_rounded,
                            size: AppSpacing.lg,
                          ),
                        ),
                        AppSpacing.md.w,
                      ],
                      if (companyName != null)
                        Expanded(
                          child: Text(
                            companyName,
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.labelSmall?.colour(
                              colors.onMedia,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EliteBadge extends StatelessWidget {
  const _EliteBadge();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return QuickContainer(
      px: AppSpacing.sm,
      py: AppSpacing.xs,
      color: colors.mediaScrim.withValues(alpha: 0.6),
      borderRadius: AppRadius.fullRadius,
      borderColor: colors.primary.withValues(alpha: 0.6),
      borderWidth: 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome, size: AppSpacing.md, color: colors.primary),
          AppSpacing.xs.w,
          Text(
            'GUARDUP ELITE',
            style: context.textTheme.labelSmall?.colour(colors.primary),
          ),
        ],
      ),
    );
  }
}
