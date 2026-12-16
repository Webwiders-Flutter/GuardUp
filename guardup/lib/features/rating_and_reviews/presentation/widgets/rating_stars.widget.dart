import 'package:flutter/material.dart';

import '/core/constants/app_sizes.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';

/// Five stars showing [rating] (1 to 5; 0 shows none filled). Tappable when
/// [onChanged] is given.
class RatingStars extends StatelessWidget {
  const RatingStars({
    super.key,
    required this.rating,
    this.onChanged,
    this.size = AppSizes.iconSm,
    this.alignment = MainAxisAlignment.start,
  });

  final int rating;
  final ValueChanged<int>? onChanged;
  final double size;
  final MainAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.ratedStars(rating),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: alignment,
        children: [
          for (var star = 1; star <= 5; star++)
            GestureDetector(
              onTap: onChanged == null ? null : () => onChanged!(star),
              behavior: HitTestBehavior.opaque,
              child: Icon(
                Icons.star_rounded,
                size: size,
                color: star <= rating
                    ? context.colors.primary
                    : context.colors.outline.withValues(alpha: 0.35),
              ),
            ),
        ],
      ),
    );
  }
}
