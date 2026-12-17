import 'package:flutter/material.dart';

import '/core/constants/app_sizes.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';

/// Five stars showing [rating] (0 to 5, including half stars). Tappable when
/// [onChanged] is given.
class RatingStars extends StatelessWidget {
  const RatingStars({
    super.key,
    required this.rating,
    this.onChanged,
    this.size = AppSizes.iconSm,
    this.alignment = MainAxisAlignment.start,
  });

  final num rating;
  final ValueChanged<int>? onChanged;
  final double size;
  final MainAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final labelValue = rating is int ? '$rating' : rating.toStringAsFixed(1);
    return Semantics(
      label: context.l10n.ratedStars(labelValue),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: alignment,
        children: [
          for (var star = 1; star <= 5; star++)
            GestureDetector(
              onTap: onChanged == null ? null : () => onChanged!(star),
              behavior: HitTestBehavior.opaque,
              child: Icon(
                rating >= star - 0.25 || rating < star - 0.75
                    ? Icons.star_rounded
                    : Icons.star_half_rounded,
                size: size,
                color: rating >= star - 0.75
                    ? context.colors.primary
                    : context.colors.outline.withValues(alpha: 0.35),
              ),
            ),
        ],
      ),
    );
  }
}
