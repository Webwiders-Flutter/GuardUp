import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/promotion.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/utils/banner_spec.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/enums/promotion_phase.enum.dart';
import '../../data/models/promotion.model.dart';
import 'promo_banner.widget.dart';

/// One of the company's own ads in its list: a management row with a small
/// picture, its run and fee, and the actions. Unlike `PromoBanner` it does not
/// look like what customers see.
class PromotionCard extends StatelessWidget {
  const PromotionCard({
    super.key,
    required this.promotion,
    required this.onEdit,
    required this.onToggle,
    required this.onRepost,
  });

  final PromotionModel promotion;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onRepost;

  @override
  Widget build(BuildContext context) {
    final phase = promotion.phaseOn(DateTime.now());
    final description = promotion.description?.trim() ?? '';
    final bannerUrl = promotion.bannerUrl;

    return WrapperCard(
      borderRadius: AppRadius.lg,
      padding: AppSpacing.md.allPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: AppRadius.md.toBorderRadius,
                child: SizedBox(
                  width: AppSizes.promoThumbnail,
                  child: AspectRatio(
                    aspectRatio: BannerSpec.aspectRatio,
                    child: bannerUrl == null
                        ? const PromoBackdrop()
                        : AppImage.network(
                            imageUrl: bannerUrl,
                            width: double.infinity,
                            height: double.infinity,
                          ),
                  ),
                ),
              ),
              AppSpacing.md.w,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      promotion.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleSmall?.semiBold(),
                    ),
                    AppSpacing.sm.h,
                    _PhaseTag(phase: phase, reason: promotion.suspensionReason),
                  ],
                ),
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            AppSpacing.md.h,
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.bodySmall?.colour(
                context.colors.onSurfaceVariant,
              ),
            ),
          ],
          AppSpacing.md.h,
          Divider(height: 1, color: context.colors.outlineVariant),
          AppSpacing.md.h,
          Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: AppSizes.iconSm,
                color: context.colors.primary,
              ),
              AppSpacing.sm.w,
              Expanded(
                child: Text(
                  '${promotion.startDate.readableDate} – '
                  '${promotion.endDate.readableDate}',
                  style: context.textTheme.bodySmall,
                ),
              ),
              AppSpacing.sm.w,
              Text(
                promotion.amount.toUsd,
                style: context.textTheme.titleSmall?.bold().colour(
                  context.colors.primary,
                ),
              ),
            ],
          ),
          if (phase == PromotionPhase.expired) ...[
            AppSpacing.md.h,
            AppButton(
              text: context.l10n.repostAd,
              size: ButtonSize.small,
              type: ButtonType.secondaryPrimary,
              onPressed: onRepost,
            ),
          ],
          if (phase.isManageable) ...[
            AppSpacing.md.h,
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    text: context.l10n.edit,
                    size: ButtonSize.small,
                    type: ButtonType.secondaryPrimary,
                    onPressed: onEdit,
                  ),
                ),
                AppSpacing.sm.w,
                Expanded(
                  child: AppButton(
                    text: promotion.status.isActive
                        ? context.l10n.turnOffAd
                        : context.l10n.turnOnAd,
                    size: ButtonSize.small,
                    type: ButtonType.secondaryOff,
                    border: BorderSide(color: context.colors.outline),
                    onPressed: onToggle,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The phase of the ad. With a suspension [reason] it gets an "i" icon,
/// and tapping the tag shows the reason.
class _PhaseTag extends StatelessWidget {
  const _PhaseTag({required this.phase, this.reason});

  final PromotionPhase phase;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final reason = this.reason;
    final tag = QuickContainer(
      px: AppSpacing.sm,
      py: AppSpacing.xs,
      color: phase.color(context).withValues(alpha: 0.12),
      borderRadius: AppRadius.full.toBorderRadius,
      borderColor: phase.color(context),
      borderWidth: 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            phase.label(context.l10n),
            style: context.textTheme.labelSmall?.colour(phase.color(context)),
          ),
          if (reason != null) ...[
            AppSpacing.xs.w,
            Icon(
              Icons.info_outline_rounded,
              size: AppSizes.iconXxs,
              color: phase.color(context),
            ),
          ],
        ],
      ),
    );
    if (reason == null) return tag;

    return Tooltip(
      message: context.l10n.adSuspensionReason(reason),
      triggerMode: TooltipTriggerMode.tap,
      showDuration: AppDurations.tooltip,
      margin: AppSpacing.lg.xPadding,
      child: tag,
    );
  }
}
