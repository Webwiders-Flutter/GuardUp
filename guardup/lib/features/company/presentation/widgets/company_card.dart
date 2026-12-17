import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '/features/rating_and_reviews/rating_and_reviews.dart';
import '../../data/models/company.model.dart';
import '/core/extensions/localization.extension.dart';

/// A luxury security company presentation card rendered across feeds and customer directories.
///
/// Features:
/// - Enclosed in high-end [WrapperCard]
/// - Left avatar circle with gold border, initials / logo, and online presence badge
/// - Company title with rating pill, and the office address
/// - Chips: active operative headcount, booking count and verified experience
/// - Full-width "Book now" action button
class CompanyCard extends StatelessWidget {
  /// The company domain model containing credentials, operational stats, and rating.
  final CompanyModel company;

  /// Optional callback when the card container is tapped.
  final VoidCallback? onTap;

  /// Optional callback when the avatar is tapped.
  final VoidCallback? onAvatarTap;

  /// Optional callback when the "Book now" action button is tapped.
  final VoidCallback? onBookNow;

  /// Whether to show the bookings count chip (hidden on guard details).
  final bool showBookings;

  const CompanyCard({
    super.key,
    required this.company,
    this.onTap,
    this.onAvatarTap,
    this.onBookNow,
    this.showBookings = true,
  });

  @override
  Widget build(BuildContext context) {
    final address = company.address?.trim() ?? '';

    return WrapperCard(
      onTap: onTap,
      borderRadius: AppRadius.xxl,
      padding: AppSpacing.mlg.allPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAvatar(context),
              AppSpacing.md.w,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Name
                    Text(
                      company.displayName,
                      style: context.textTheme.titleMedium?.bold(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    AppSpacing.xxs.h,
                    // Rating & reviews (like BodyGuardCard)
                    Row(
                      children: [
                        RatingStars(
                          rating: company.rating,
                          size: AppSizes.iconXs,
                        ),
                        Text(
                          '  •  ',
                          style: context.textTheme.labelMedium
                              ?.regular()
                              .colour(context.colors.onSurfaceVariant),
                        ),
                        Expanded(
                          child: Text(
                            '${company.reviewCount} reviews',
                            style: context.textTheme.labelMedium
                                ?.regular()
                                .colour(context.colors.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (address.isNotEmpty) ...[
                      AppSpacing.xxs.h,
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: AppSizes.iconXs,
                            color: context.colors.onSurfaceVariant,
                          ),
                          AppSpacing.xxs.w,
                          Expanded(
                            child: Text(
                              address,
                              style: context.textTheme.labelMedium
                                  ?.regular()
                                  .colour(context.colors.onSurfaceVariant),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    AppSpacing.sm.h,

                    // Active guards, bookings and experience
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildActiveGuardsPill(context),
                        if (showBookings)
                          _buildInfoChip(
                            context,
                            Icons.event_available_outlined,
                            company.bookingsCount,
                          ),
                        _buildInfoChip(
                          context,
                          Icons.workspace_premium_outlined,
                          company.experienceYearsFormatted,
                          color: context.colors.primary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (onBookNow != null) ...[
            AppSpacing.md.h,
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    text: context.l10n.bookNow,
                    type: ButtonType.secondaryPrimary,
                    size: ButtonSize.small,
                    border: BorderSide(
                      color: context.colors.primary.withValues(alpha: 0.35),
                      width: 0.8,
                    ),
                    backgroundColor: context.colors.primary.withValues(
                      alpha: 0.08,
                    ),
                    foregroundColor: context.colors.primary,
                    borderRadius: AppRadius.sm.toBorderRadius,
                    onPressed: onBookNow,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // SUBCOMPONENTS
  // ===========================================================================

  Widget _buildAvatar(BuildContext context) {
    final logoUrl = company.logoUrl;
    final isNetwork = logoUrl != null && logoUrl.startsWith('http');

    final avatarContainer = QuickContainer(
      shape: QuickContainerShape.circle,
      w: 16.wPercent(context),
      h: 16.wPercent(context),
      color: context.colors.surfaceDim,
      border: Border.all(color: context.colors.primary, width: 1.5),
      alignment: Alignment.center,
      child: logoUrl != null
          ? ClipOval(
              child: isNetwork
                  ? AppImage.network(
                      imageUrl: logoUrl,
                      width: 54,
                      height: 54,
                      fit: BoxFit.cover,
                    )
                  : AppImage.asset(
                      assetPath: logoUrl,
                      width: 54,
                      height: 54,
                      fit: BoxFit.cover,
                    ),
            )
          : Text(
              company.initials ?? company.displayName.getInitials(),
              style: context.textTheme.titleMedium?.bold().colour(
                context.colors.primary,
              ),
            ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (onAvatarTap != null)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAvatarTap,
            child: avatarContainer,
          )
        else
          avatarContainer,
        if (company.isOnline)
          Positioned(
            right: 0,
            bottom: 4,
            child: QuickContainer(
              shape: QuickContainerShape.circle,
              color: context.colors.surface,
              p: 4,
              child: QuickContainer(
                shape: QuickContainerShape.circle,
                color: context.colors.success,
                w: 10,
                h: 10,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildActiveGuardsPill(BuildContext context) {
    return QuickContainer(
      radius: AppRadius.full,
      color: context.colors.success.withValues(alpha: 0.12),
      px: AppSpacing.sm,
      py: 3.0,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          QuickContainer(
            shape: QuickContainerShape.circle,
            color: context.colors.success,
            w: 6,
            h: 6,
          ),
          AppSpacing.xs.w,
          Text(
            '${company.activeGuards.toCountBucketText} Guards Active',
            style: context.textTheme.labelSmall?.colour(context.colors.success),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(
    BuildContext context,
    IconData icon,
    String text, {
    Color? color,
  }) {
    final tone = color ?? context.colors.onSurfaceVariant;
    return QuickContainer(
      radius: AppRadius.full,
      color: context.colors.surfaceDim,
      px: AppSpacing.sm,
      py: 3.0,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: AppSizes.iconXs, color: tone),
          AppSpacing.xxs.w,
          Text(
            text,
            style: context.textTheme.labelSmall?.regular().colour(tone),
          ),
        ],
      ),
    );
  }
}
