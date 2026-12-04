import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_durations.dart';
import '/core/constants/app_sizes.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';

/// Round heart that saves / unsaves a bodyguard to the customer's "My Guards".
///
/// Stateless: [isSaved] comes from `BodyGuardModel.isSaved` in the owning
/// bloc, and [onPressed] dispatches that bloc's toggle event.
class GuardSaveButton extends StatelessWidget {
  const GuardSaveButton({
    super.key,
    required this.isSaved,
    required this.onPressed,
    this.size = AppSizes.avatarMd,
    this.iconSize = AppSizes.iconMd,
  });

  final bool isSaved;
  final VoidCallback? onPressed;

  /// Diameter of the circle.
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Semantics(
      button: true,
      selected: isSaved,
      label: isSaved
          ? context.l10n.removeFromMyGuards
          : context.l10n.saveToMyGuards,
      child: QuickContainer(
        w: size,
        h: size,
        shape: QuickContainerShape.circle,
        color: colors.surfaceDim.withValues(alpha: 0.85),
        border: Border.all(
          color: colors.primary.withValues(alpha: 0.4),
          width: 0.8,
        ),
        alignment: Alignment.center,
        onTap: onPressed,
        child: AnimatedSwitcher(
          duration: AppDurations.fast,
          transitionBuilder: (child, animation) =>
              ScaleTransition(scale: animation, child: child),
          child: Icon(
            isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            key: ValueKey(isSaved),
            size: iconSize,
            color: colors.primary,
          ),
        ),
      ),
    );
  }
}
