import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/bloc/pagination/pagination.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '../../bloc/reviews/reviews_bloc.dart';
import '../../data/models/review.model.dart';
import '../../data/models/review_filters.model.dart';
import 'review_card.widget.dart';

/// The "Reviews" tab of a guard or a company: their average rating and review
/// count on top, then every review, newest first, a page at a time.
///
/// [rating] and [reviewCount] are the profile's own columns (kept up to date
/// by the database); the list comes from [ReviewsBloc].
class ReviewsTab extends StatelessWidget {
  const ReviewsTab({
    super.key,
    required this.filters,
    required this.rating,
    required this.reviewCount,
    this.padding,
  });

  /// Whose reviews to list.
  final ReviewFilters filters;
  final double rating;
  final int reviewCount;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          sl<ReviewsBloc>(param1: filters)
            ..add(const PaginationLoadRequested()),
      child: _ReviewsView(
        rating: rating,
        reviewCount: reviewCount,
        padding: padding ?? context.horizontalEdgeInsets,
      ),
    );
  }
}

class _ReviewsView extends StatefulWidget {
  const _ReviewsView({
    required this.rating,
    required this.reviewCount,
    required this.padding,
  });

  final double rating;
  final int reviewCount;
  final EdgeInsets padding;

  @override
  State<_ReviewsView> createState() => _ReviewsViewState();
}

class _ReviewsViewState extends State<_ReviewsView> {
  late final PaginationController<ReviewModel> _controller;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<ReviewsBloc>();
    _controller = PaginationController<ReviewModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async => bloc.add(const PaginationLoadRequested()),
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ReviewsBloc, ReviewsState>(
      listenWhen: (previous, current) =>
          previous.pagination != current.pagination,
      listener: (context, state) => _controller.updateState(state.pagination),
      child: AppPagination<ReviewModel>.list(
        controller: _controller,
        padding: widget.padding + AppSpacing.md.yPadding,
        header: Padding(
          padding: AppSpacing.lg.bPadding,
          child: _RatingSummary(
            rating: widget.rating,
            reviewCount: widget.reviewCount,
          ),
        ),
        separatorBuilder: (context, index) => AppSpacing.md.h,
        emptyBuilder: (context) => Padding(
          padding: AppSpacing.xxl.allPadding,
          child: Center(
            child: Text(
              context.l10n.noReviewsYet,
              style: context.textTheme.bodyMedium?.colour(
                context.colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
        itemBuilder: (context, review, index) => ReviewCard(review: review),
      ),
    );
  }
}

class _RatingSummary extends StatelessWidget {
  const _RatingSummary({required this.rating, required this.reviewCount});

  final double rating;
  final int reviewCount;

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.md,
      radius: AppRadius.lg,
      color: context.colors.surfaceContainer,
      borderColor: context.colors.outlineVariant.withValues(alpha: 0.5),
      borderWidth: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                rating.toStringAsFixed(1),
                style: context.textTheme.headlineMedium?.bold(),
              ),
              AppSpacing.xs.w,
              Icon(
                Icons.star_rounded,
                color: context.colors.primary,
                size: AppSizes.iconLg,
              ),
            ],
          ),
          AppSpacing.xxs.h,
          Text(
            context.l10n.basedOnReviews(reviewCount),
            style: context.textTheme.bodySmall?.colour(
              context.colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
