import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/core/utils/banner_spec.dart';
import '/features/users/presentation/widgets/review.widgets.dart';
import '/shared/widgets/feedbacks/widgets/app_file_viewer.dart';
import '/shared/widgets/misc/app_show_more_text.dart';
import '/shared/widgets/sections/app_image.dart';
import '../../data/models/promotion.model.dart';
import 'promotion_status_chip.widget.dart';

/// First card of the ad details: the banner beside its status, title and
/// description. Tapping the banner opens it full screen.
class AdSummaryCard extends StatelessWidget {
  const AdSummaryCard({super.key, required this.promotion});

  final PromotionModel promotion;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final bannerUrl = promotion.bannerUrl;
    final description = promotion.description?.trim() ?? '';

    return QuickContainer(
      p: AppSpacing.lg,
      radius: AppRadius.lg,
      color: colors.surface,
      border: Border.all(color: colors.borderLight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.lg,
            children: [
              Expanded(
                flex: 2,
                child: AspectRatio(
                  aspectRatio: BannerSpec.aspectRatio,
                  child: bannerUrl == null
                      ? QuickContainer(
                          radius: AppRadius.md,
                          color: colors.backgroundLight,
                          border: Border.all(color: colors.borderLight),
                          alignment: Alignment.center,
                          child: Text(
                            'No banner',
                            style: context.textTheme.bodySmall?.colour(
                              colors.onSurfaceSecondary,
                            ),
                          ),
                        )
                      : AppImage.network(
                          imageUrl: bannerUrl,
                          width: double.infinity,
                          height: double.infinity,
                          borderRadius: AppRadius.mdRadius,
                          onTap: () => AppFileViewer.show(
                            context: context,
                            title: promotion.title,
                            fileUrl: bannerUrl,
                          ),
                        ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.sm,
                  children: [
                    PromotionStatusChip(promotion: promotion),
                    AppShowMoreText(
                      text: promotion.title,
                      style: context.textTheme.titleMedium?.bold(),
                      dialogTitle: 'Advertisement Title',
                    ),
                    if (description.isNotEmpty)
                      AppShowMoreText(
                        text: description,
                        maxLines: 3,
                        style: context.textTheme.bodySmall?.colour(
                          colors.onSurfaceSecondary,
                        ),
                        dialogTitle: 'Advertisement Description',
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (promotion.suspensionReason case final reason?)
            RejectionReasonNote(label: 'Suspension reason', reason: reason),
        ],
      ),
    );
  }
}
