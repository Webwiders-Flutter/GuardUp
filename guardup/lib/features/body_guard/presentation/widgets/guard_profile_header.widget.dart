import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/extensions/number.extension.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/sections/app_image.dart';
import 'featured_badge.widget.dart';
import 'guard_save_button.widget.dart';
import '/core/extensions/localization.extension.dart';

/// Top hero card featuring operative photo, verified officer badge, name,
/// specialization, and hourly rate.
class GuardProfileHeaderWidget extends StatelessWidget {
  final String name;

  /// One line under the name; hidden when null or empty.
  final String? specialization;
  final double hourlyRate;
  final String imagePath;
  final bool isVerified;
  final VoidCallback? onImageTap;

  /// Shows the "Featured" tag (`BodyGuardModel.isFeatured`).
  final bool isFeatured;

  /// Heart state (`BodyGuardModel.isSaved`).
  final bool isSaved;

  /// Saves / unsaves the guard. The heart is hidden when null (non-customers).
  final VoidCallback? onSaveToggle;

  const GuardProfileHeaderWidget({
    super.key,
    this.name = 'Vikram Singh',
    this.specialization,
    this.hourlyRate = 60.0,
    required this.imagePath,
    this.isVerified = true,
    this.onImageTap,
    this.isFeatured = false,
    this.isSaved = false,
    this.onSaveToggle,
  });

  @override
  Widget build(BuildContext context) {
    final isNetwork = imagePath.startsWith('http');

    return QuickContainer(
      w: double.infinity,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      color: context.colors.surfaceContainer,
      border: Border.all(
        color: context.colors.primary.withValues(alpha: 0.3),
        width: 0.7,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Operative Photo with Top-Right Verified Badge
          GestureDetector(
            onTap: onImageTap,
            behavior: HitTestBehavior.opaque,
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.all(
                    Radius.circular(AppRadius.lg),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 190,
                    child: isNetwork
                        ? AppImage.network(
                            imageUrl: imagePath,
                            fit: BoxFit.cover,
                          )
                        : AppImage.asset(
                            assetPath: imagePath.isNotEmpty
                                ? imagePath
                                : Assets.images.profilePicture.path,
                            fit: BoxFit.cover,
                          ),
                  ),
                ),

                // Gradient fade overlay at bottom of photo
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: 60,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          context.colors.surfaceContainer.withValues(
                            alpha: 0.2,
                          ),
                          context.colors.surfaceContainer.withValues(
                            alpha: 0.6,
                          ),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                ),

                // Save to My Guards (customers)
                if (onSaveToggle != null)
                  Positioned(
                    top: AppSpacing.md,
                    left: AppSpacing.md,
                    child: GuardSaveButton(
                      isSaved: isSaved,
                      onPressed: onSaveToggle,
                    ),
                  ),

                // Verified Officer + Featured badges
                if (isVerified || isFeatured)
                  Positioned(
                    top: AppSpacing.md,
                    right: AppSpacing.md,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isVerified)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: context.colors.surfaceDim.withValues(
                                alpha: 0.85,
                              ),
                              borderRadius: BorderRadius.circular(
                                AppRadius.full,
                              ),
                              border: Border.all(
                                color: context.colors.primary.withValues(
                                  alpha: 0.6,
                                ),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: context.colors.success,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                AppSpacing.xs.w,
                                Text(
                                  context.l10n.verifiedOfficer,
                                  style: context.textTheme.labelSmall
                                      ?.copyWith(
                                        fontSize: 9.5,
                                        letterSpacing: 0.8,
                                      )
                                      .colour(context.colors.primary),
                                ),
                              ],
                            ),
                          ),
                        if (isFeatured) ...[
                          if (isVerified) AppSpacing.xs.h,
                          const FeaturedBadge(),
                        ],
                      ],
                    ),
                  ),

                // Operative Name, Specialization, and Rate
                Positioned(
                  bottom: 10,
                  left: 20,
                  right: 20,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    name,
                                    style: context.textTheme.titleMedium
                                        ?.bold()
                                        .colour(context.colors.onSurface),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isVerified) ...[
                                  AppSpacing.xs.w,
                                  Assets.svg.verifiedBadge.svg(
                                    width: 20,
                                    height: 20,
                                  ),
                                ],
                              ],
                            ),
                            if (specialization?.isNotEmpty ?? false) ...[
                              AppSpacing.xxs.h,
                              Text(
                                specialization!,
                                style: context.textTheme.bodySmall
                                    ?.copyWith(fontSize: 10)
                                    .colour(context.colors.primary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),

                      // Hourly Rate Column
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            context.l10n.rate,
                            style: context.textTheme.labelSmall
                                ?.copyWith(fontSize: 10)
                                .colour(
                                  context.colors.onSurfaceVariant.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                          ),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: hourlyRate.toUsd,
                                  style: context.textTheme.titleMedium
                                      ?.bold()
                                      .colour(context.colors.primary),
                                ),
                                TextSpan(
                                  text: context.l10n.perHourSlashSpaced,
                                  style: context.textTheme.labelSmall
                                      ?.copyWith(fontSize: 10)
                                      .colour(
                                        context.colors.onSurfaceVariant
                                            .withValues(alpha: 0.6),
                                      ),
                                ),
                              ],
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
        ],
      ),
    );
  }
}
