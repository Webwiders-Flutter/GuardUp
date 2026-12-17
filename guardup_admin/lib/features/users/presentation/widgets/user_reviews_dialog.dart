import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_dialog.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../data/models/review.model.dart';
import '../../data/models/review_filters.model.dart';
import '../../di/users.providers.dart';

/// Modal popup listing paginated reviews for a user (company, bodyguard, or customer).
class UserReviewsDialog extends ConsumerWidget {
  const UserReviewsDialog({super.key, required this.reviewsKey});

  final UserReviewsKey reviewsKey;

  static Future<void> show({
    required BuildContext context,
    required String title,
    required UserReviewsKey reviewsKey,
  }) {
    return AppDialogs.show<void>(
      context: context,
      title: title,
      icon: Icon(Icons.reviews_outlined, color: context.colors.primary),
      maxWidth: 640,
      maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      child: UserReviewsDialog(reviewsKey: reviewsKey),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncReviews = ref.watch(userReviewsControllerProvider(reviewsKey));
    final controller = ref.read(
      userReviewsControllerProvider(reviewsKey).notifier,
    );

    return asyncReviews.when(
      skipLoadingOnReload: true,
      loading: () => const SizedBox(
        height: 220,
        child: AppStateView(type: AppViewType.loading),
      ),
      error: (_, _) => SizedBox(
        height: 220,
        child: AppStateView(
          type: AppViewType.error,
          message: 'Failed to load reviews',
          subtitle: asyncReviews.errorMessage,
          actionText: 'Retry',
          onAction: () => controller.loadPage(page: 1),
        ),
      ),
      data: (pagination) {
        if (pagination.items.isEmpty) {
          return const SizedBox(
            height: 180,
            child: AppStateView(
              type: AppViewType.empty,
              message: 'No reviews yet',
              subtitle:
                  'Reviews submitted for completed bookings will appear here.',
            ),
          );
        }

        final totalPages = (pagination.total / pagination.pageSize)
            .ceil()
            .clamp(1, 999999);

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < pagination.items.length; i++) ...[
              if (i > 0) AppSpacing.sm.h,
              _ReviewTile(review: pagination.items[i]),
            ],
            if (totalPages > 1) ...[
              AppSpacing.md.h,
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Page ${pagination.page} of $totalPages (${pagination.total} total)',
                    style: context.textTheme.bodySmall?.colour(
                      context.colors.onSurfaceSecondary,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppButton.outline(
                        text: 'Previous',
                        size: ButtonSize.small,
                        fullWidth: false,
                        onPressed: pagination.page > 1
                            ? () =>
                                  controller.loadPage(page: pagination.page - 1)
                            : null,
                      ),
                      AppSpacing.sm.w,
                      AppButton.outline(
                        text: 'Next',
                        size: ButtonSize.small,
                        fullWidth: false,
                        onPressed: pagination.page < totalPages
                            ? () =>
                                  controller.loadPage(page: pagination.page + 1)
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});

  final ReviewModel review;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = review.reviewText?.trim() ?? '';

    return QuickContainer(
      p: AppSpacing.md,
      radius: AppRadius.md,
      color: colors.backgroundLight,
      border: Border.all(color: colors.borderLight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  review.customerName.isNotEmpty
                      ? review.customerName
                      : 'Customer',
                  style: context.textTheme.titleSmall?.bold(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              AppSpacing.sm.w,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var star = 1; star <= 5; star++)
                    Icon(
                      Icons.star_rounded,
                      size: AppSpacing.md,
                      color: star <= review.rating
                          ? colors.primary
                          : colors.borderLight,
                    ),
                ],
              ),
            ],
          ),
          AppSpacing.xs.h,
          Text(
            review.createdAt.readableDate,
            style: context.textTheme.bodySmall?.colour(
              colors.onSurfaceSecondary,
            ),
          ),
          if (text.isNotEmpty) ...[
            AppSpacing.sm.h,
            Text(
              text,
              style: context.textTheme.bodyMedium?.colour(colors.onSurface),
            ),
          ],
        ],
      ),
    );
  }
}
