import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/company.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/booking/data/models/booking.model.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_dialog.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/sections/app_image.dart';
import '../../bloc/review_form/review_form_bloc.dart';
import '../../data/models/review.model.dart';
import 'rating_stars.widget.dart';

/// The Rate & Review popup of a completed [BookingModel].
///
/// Closes with the saved [ReviewModel] once the review was submitted, or with
/// `null` when dismissed. The rating goes to every guard of the booking (and
/// its company), so the popup names who is being rated rather than one guard.
class RateExperienceWidget extends StatefulWidget {
  const RateExperienceWidget({super.key, required this.booking});

  final BookingModel booking;

  /// Shows the popup and returns the saved review, if any.
  static Future<ReviewModel?> showDialog({
    required BuildContext context,
    required BookingModel booking,
  }) {
    return AppDialogs.show<ReviewModel?>(
      context: context,
      showHeader: false,
      padding: EdgeInsets.zero,
      backgroundColor: context.colors.transparent,
      child: BlocProvider(
        create: (_) =>
            sl<ReviewFormBloc>(param1: booking.id, param2: booking.customerId),
        child: RateExperienceWidget(booking: booking),
      ),
    );
  }

  @override
  State<RateExperienceWidget> createState() => _RateExperienceWidgetState();
}

class _RateExperienceWidgetState extends State<RateExperienceWidget> {
  final _reviewController = TextEditingController();

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  void _submit() => context.read<ReviewFormBloc>().add(
    ReviewSubmitted(text: _reviewController.text),
  );

  @override
  Widget build(BuildContext context) {
    return BlocListener<ReviewFormBloc, ReviewFormState>(
      listenWhen: (previous, current) =>
          previous.submitStatus != current.submitStatus,
      listener: (context, state) {
        final review = state.submitStatus.dataOrNull;
        if (state.submitStatus.isSuccess && review != null) {
          Navigator.of(context).pop(review);
        }
      },
      child: QuickContainer(
        radius: AppRadius.round,
        color: context.colors.surfaceDim,
        border: Border.all(
          color: context.colors.primary.withValues(alpha: 0.6),
          width: 1.5,
        ),
        p: AppSpacing.xl,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l10n.rateYourExperience,
              textAlign: TextAlign.center,
              style: context.textTheme.headlineMedium
                  ?.bold()
                  .colour(context.colors.primary)
                  .decreaseSize(2),
            ),
            AppSpacing.lg.h,
            _RecipientCard(booking: widget.booking),
            AppSpacing.xl.h,
            BlocSelector<ReviewFormBloc, ReviewFormState, int>(
              selector: (state) => state.rating,
              builder: (context, rating) => RatingStars(
                rating: rating,
                size: AppSizes.iconHuge,
                alignment: MainAxisAlignment.center,
                onChanged: (value) => context.read<ReviewFormBloc>().add(
                  ReviewRatingChanged(value),
                ),
              ),
            ),
            AppSpacing.sm.h,
            Text(
              context.l10n.reviewAppliesToAllGuards,
              textAlign: TextAlign.center,
              style: context.textTheme.labelSmall?.colour(
                context.colors.onSurfaceVariant,
              ),
            ),
            AppSpacing.xl.h,
            AppTextField(
              controller: _reviewController,
              decoration: InputDecoration(hintText: context.l10n.typeHere),
              maxLines: 4,
              minLines: 4,
              maxLength: 1000,
              fillColor: context.colors.surfaceContainerHigh,
              style: context.textTheme.bodyMedium?.colour(
                context.colors.onMedia,
              ),
            ),
            BlocBuilder<ReviewFormBloc, ReviewFormState>(
              buildWhen: (previous, current) =>
                  previous.submitStatus != current.submitStatus,
              builder: (context, state) {
                final status = state.submitStatus;
                if (!status.isFailure) return const SizedBox.shrink();
                return Padding(
                  padding: AppSpacing.sm.tPadding,
                  child: Text(
                    context.apiErrorText(
                      status.errorOrNull,
                      fallback: status.errorMessageOrNull,
                    ),
                    textAlign: TextAlign.center,
                    style: context.textTheme.bodySmall?.colour(
                      context.colors.error,
                    ),
                  ),
                );
              },
            ),
            AppSpacing.xl.h,
            BlocBuilder<ReviewFormBloc, ReviewFormState>(
              buildWhen: (previous, current) =>
                  previous.canSubmit != current.canSubmit ||
                  previous.isSubmitting != current.isSubmitting,
              builder: (context, state) => AppButton(
                text: context.l10n.submit,
                size: ButtonSize.normal,
                isLoading: state.isSubmitting,
                onPressed: state.canSubmit ? _submit : null,
              ),
            ),
            BlocSelector<ReviewFormBloc, ReviewFormState, bool>(
              selector: (state) => state.rating == 0,
              builder: (context, noRating) => noRating
                  ? Padding(
                      padding: AppSpacing.sm.tPadding,
                      child: Text(
                        context.l10n.reviewRatingRequired,
                        textAlign: TextAlign.center,
                        style: context.textTheme.labelSmall?.colour(
                          context.colors.onSurfaceVariant,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Who is rated: the company, or the booking's guards.
class _RecipientCard extends StatelessWidget {
  const _RecipientCard({required this.booking});

  final BookingModel booking;

  @override
  Widget build(BuildContext context) {
    final guards = booking.bodyguards ?? const [];
    final company = booking.company;
    final name = company != null
        ? company.displayName
        : guards.map((guard) => guard.name).join(', ');
    final imageUrl = company != null
        ? company.logoUrl
        : guards.firstOrNull?.profileImageUrl;

    return QuickContainer(
      radius: AppRadius.md,
      color: context.colors.surfaceContainerHigh.withValues(alpha: 0.5),
      border: Border.all(
        color: context.colors.outlineVariant.withValues(alpha: 0.4),
      ),
      p: AppSpacing.sm,
      child: Row(
        children: [
          imageUrl != null && imageUrl.startsWith('http')
              ? AppImage.network(
                  imageUrl: imageUrl,
                  width: AppSizes.avatarSmd,
                  height: AppSizes.avatarSmd,
                  fit: BoxFit.cover,
                  borderRadius: AppRadius.sm.toBorderRadius,
                )
              : AppImage.asset(
                  assetPath: Assets.images.profilePicture.path,
                  width: AppSizes.avatarSmd,
                  height: AppSizes.avatarSmd,
                  fit: BoxFit.cover,
                  borderRadius: AppRadius.sm.toBorderRadius,
                ),
          AppSpacing.md.w,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: context.textTheme.bodyMedium?.bold(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                AppSpacing.xxs.h,
                Text(
                  booking.bookingNumber,
                  style: context.textTheme.labelSmall?.colour(
                    context.colors.primary,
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
