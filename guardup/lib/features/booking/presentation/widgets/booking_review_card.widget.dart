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
import '/features/rating_and_reviews/data/models/review.model.dart';
import '/features/rating_and_reviews/presentation/widgets/rating_stars.widget.dart';

/// The customer's review of a booking: stars, when, and the text if any.
class BookingReviewCard extends StatelessWidget {
  const BookingReviewCard({super.key, required this.review});

  final ReviewModel review;

  @override
  Widget build(BuildContext context) {
    final text = review.reviewText?.trim() ?? '';

    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.lg,
      radius: AppRadius.lg,
      color: context.colors.surfaceContainer,
      borderColor: context.colors.outlineVariant.withValues(alpha: 0.5),
      borderWidth: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.yourReview,
            style: context.textTheme.titleSmall?.bold(),
          ),
          AppSpacing.sm.h,
          Row(
            children: [
              RatingStars(rating: review.rating, size: AppSizes.iconMd),
              AppSpacing.sm.w,
              Expanded(
                child: Text(
                  review.createdAt.timeAgo,
                  style: context.textTheme.labelSmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          if (text.isNotEmpty) ...[
            AppSpacing.md.h,
            Text(
              text,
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
