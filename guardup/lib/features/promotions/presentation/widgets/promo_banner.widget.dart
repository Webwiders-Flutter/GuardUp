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
import '/core/utils/banner_spec.dart';
import '/shared/widgets/buttons/app_button.dart';

/// One ad: the company's image behind the "GuardUp Elite" badge, its text and
/// a "Book Now" button.
///
/// Takes the width it is given in [BannerSpec.aspectRatio] and scales its whole
/// content with it, so it looks the same everywhere.
class PromoBanner extends StatelessWidget {
  const PromoBanner({
    super.key,
    this.image,
    required this.title,
    this.description,
    this.companyName,
    this.onBookNow,
  });

  /// Fills the banner behind the text; [PromoBackdrop] without one.
  final Widget? image;
  final String title;
  final String? description;
  final String? companyName;

  /// Also runs when the banner itself is tapped. `null` hides the button.
  final VoidCallback? onBookNow;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: BannerSpec.aspectRatio,
      child: FittedBox(
        child: SizedBox(
          width: AppSizes.promoBannerWidth,
          height: AppSizes.promoBannerWidth / BannerSpec.aspectRatio,
          // The layout has a fixed size, so very large system fonts are
          // capped instead of overflowing it.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: AppSizes.promoBannerMaxTextScale,
            child: Builder(builder: _buildContent),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final description = this.description?.trim() ?? '';
    final companyName = this.companyName;

    return GestureDetector(
      onTap: onBookNow,
      child: ClipRRect(
        borderRadius: AppRadius.lg.toBorderRadius,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image ?? const PromoBackdrop(),
            // Keeps the text readable on any photo.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    context.colors.mediaScrim.withValues(alpha: 0.94),
                    context.colors.mediaScrim.withValues(alpha: 0.7),
                    context.colors.mediaScrim.withValues(alpha: 0.15),
                  ],
                  stops: const [0, 0.55, 1],
                ),
                border: Border.all(
                  color: context.colors.primary.withValues(alpha: 0.35),
                ),
                borderRadius: AppRadius.lg.toBorderRadius,
              ),
            ),
            Padding(
              padding: AppSpacing.lg.allPadding,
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
                      context.colors.onMedia,
                    ),
                  ),
                  if (description.isNotEmpty) ...[
                    AppSpacing.xxs.h,
                    Text(
                      description,
                      maxLines: BannerSpec.descriptionLines,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.colour(
                        context.colors.onMedia.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                  AppSpacing.sm.h,
                  Row(
                    children: [
                      if (onBookNow != null) ...[
                        AppButton(
                          text: context.l10n.bookNowTitleCase,
                          size: ButtonSize.small,
                          isFlexible: true,
                          onPressed: onBookNow,
                          trailing: const Icon(Icons.arrow_forward_rounded),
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
                              context.colors.onMedia,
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

/// Stands in for the picture of an ad that has none.
class PromoBackdrop extends StatelessWidget {
  const PromoBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = context.colors.primary;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [context.colors.mediaScrim, primary],
        ),
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: AppSpacing.xl.allPadding,
          child: FittedBox(
            child: Icon(
              Icons.shield_rounded,
              size: AppSizes.iconColossal * 2,
              color: context.colors.onMedia.withValues(alpha: 0.35),
            ),
          ),
        ),
      ),
    );
  }
}

class _EliteBadge extends StatelessWidget {
  const _EliteBadge();

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      px: AppSpacing.sm,
      py: AppSpacing.xs,
      color: context.colors.mediaScrim.withValues(alpha: 0.6),
      borderRadius: AppRadius.full.toBorderRadius,
      borderColor: context.colors.primary.withValues(alpha: 0.6),
      borderWidth: 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.auto_awesome,
            size: AppSizes.iconXxs,
            color: context.colors.primary,
          ),
          AppSpacing.xs.w,
          Text(
            context.l10n.guardupElite,
            style: context.textTheme.labelSmall?.colour(context.colors.primary),
          ),
        ],
      ),
    );
  }
}
