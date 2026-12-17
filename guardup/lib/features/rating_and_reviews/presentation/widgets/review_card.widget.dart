import 'package:flutter/material.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/models/review.model.dart';
import 'rating_stars.widget.dart';

/// A single review card displaying reviewer name, star rating,
/// relative timestamp, optional event type label, and the review body text.
///
/// Matches the GuardUp luxury dark-card design language.
class ReviewCard extends StatelessWidget {
  /// The review data to render.
  final ReviewModel review;

  /// Optional label shown beside the timestamp (e.g. a booking number).
  final String? eventTypeLabel;

  /// Optional tap callback for the entire card.
  final VoidCallback? onTap;

  const ReviewCard({
    super.key,
    required this.review,
    this.eventTypeLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final subtitleLabel = eventTypeLabel;
    final text = review.reviewText?.trim() ?? '';

    return WrapperCard(
      onTap: onTap,
      padding: AppSpacing.lg.allPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ----------------------------------------------------------------
          // Row 1: Reviewer name  |  Star rating
          // ----------------------------------------------------------------
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Reviewer Name
              Expanded(
                child: Text(
                  review.customerName,
                  style: context.textTheme.titleSmall?.bold(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppSpacing.sm.w,

              // Star rating
              RatingStars(rating: review.rating, size: AppSizes.iconSm),
            ],
          ),

          AppSpacing.xs.h,

          // ----------------------------------------------------------------
          // Row 2: Time ago  •  Event type label
          // ----------------------------------------------------------------
          Row(
            children: [
              Text(
                review.createdAt.timeAgo,
                style: context.textTheme.labelSmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
              if (subtitleLabel != null) ...{
                Text(
                  ' • ',
                  style: context.textTheme.labelSmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
                Expanded(
                  child: Text(
                    subtitleLabel,
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              },
            ],
          ),

          // ----------------------------------------------------------------
          // Row 3: Review text in quotes (the text is optional)
          // ----------------------------------------------------------------
          if (text.isNotEmpty) ...[
            AppSpacing.md.h,
            Text(
              '"$text"',
              style: context.textTheme.bodySmall
                  ?.colour(context.colors.onSurfaceVariant)
                  .lineHeight(1.4),
            ),
          ],
        ],
      ),
    );
  }
}
