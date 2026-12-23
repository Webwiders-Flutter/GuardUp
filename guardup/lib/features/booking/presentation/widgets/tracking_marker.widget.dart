import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/sections/app_image.dart';
import '../models/tracked_point.dart';

/// A person's photo on the tracking map. Tapping it ([onTap]) shows their name
/// and when the position was last updated above the photo.
class TrackingMarker extends StatelessWidget {
  const TrackingMarker({
    super.key,
    required this.point,
    required this.selected,
    required this.onTap,
  });

  /// Marker box; the photo fills it and the point sits at its center.
  static const double size = AppSizes.avatarSmd;
  static const double _bubbleWidth = 200;

  final TrackedPoint point;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasImage = point.imageUrl?.startsWith('http') ?? false;
    final border = point.isCustomer ? colors.info : colors.primary;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        GestureDetector(
          onTap: onTap,
          child: QuickContainer(
            w: size,
            h: size,
            shape: QuickContainerShape.circle,
            clipBehavior: Clip.hardEdge,
            color: colors.surfaceContainer,
            borderColor: border,
            borderWidth: selected ? 3 : 2,
            child: hasImage
                ? AppImage.network(
                    imageUrl: point.imageUrl!,
                    fit: BoxFit.cover,
                    // Keeps the photo inside the border.
                    shape: BoxShape.circle,
                    placeholder: _DefaultPhoto(isCustomer: point.isCustomer),
                    errorWidget: _DefaultPhoto(isCustomer: point.isCustomer),
                  )
                : _DefaultPhoto(isCustomer: point.isCustomer),
          ),
        ),
        if (selected)
          Positioned(
            bottom: size + AppSpacing.xs,
            left: -(_bubbleWidth - size) / 2,
            width: _bubbleWidth,
            child: Center(child: _InfoBubble(point: point)),
          ),
      ],
    );
  }
}

/// Shown without a photo, while it loads and when it cannot be loaded: a faded
/// GuardUp shield for a guard, a person icon for the customer.
class _DefaultPhoto extends StatelessWidget {
  const _DefaultPhoto({required this.isCustomer});

  static const double _logoOpacity = 0.7;

  final bool isCustomer;

  @override
  Widget build(BuildContext context) {
    if (isCustomer) {
      return Icon(
        Icons.person_rounded,
        size: AppSizes.iconLg,
        color: context.colors.onSurfaceVariant,
      );
    }
    return Opacity(
      opacity: _logoOpacity,
      child: Padding(
        padding: AppSpacing.sm.allPadding,
        child: AppImage.asset(
          assetPath: Assets.images.appLogoMark.path,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

class _InfoBubble extends StatelessWidget {
  const _InfoBubble({required this.point});

  final TrackedPoint point;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final updated = point.updatedAt;
    final name = point.isCustomer
        ? l10n.trackingYou
        : (point.name.isEmpty ? l10n.bodyguard : point.name);

    return QuickContainer(
      px: AppSpacing.md,
      py: AppSpacing.sm,
      radius: AppRadius.lg,
      color: context.colors.surface,
      borderColor: context.colors.primary.withValues(alpha: 0.5),
      borderWidth: 1,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelLarge?.bold().colour(
              context.colors.onSurface,
            ),
          ),
          if (updated != null)
            Text(
              l10n.trackingUpdated(updated.timeAgo),
              style: context.textTheme.labelSmall?.colour(
                context.colors.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
