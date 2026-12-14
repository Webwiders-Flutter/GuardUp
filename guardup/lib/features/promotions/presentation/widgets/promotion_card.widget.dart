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
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/enums/promotion_phase.enum.dart';
import '../../data/models/promotion.model.dart';
import 'promo_banner.widget.dart';

/// One of the company's own ads in its list.
class PromotionCard extends StatelessWidget {
  const PromotionCard({
    super.key,
    required this.promotion,
    required this.onEdit,
    required this.onToggle,
    required this.onRepost,
    required this.canRepost,
  });

  final PromotionModel promotion;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onRepost;

  /// A repost is a new ad. `null` (not known yet) hides the button and `false`
  /// disables it.
  final bool? canRepost;

  @override
  Widget build(BuildContext context) {
    final phase = promotion.phaseOn(DateTime.now());

    return WrapperCard(
      borderRadius: AppRadius.lg,
      padding: AppSpacing.md.allPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              if (promotion.bannerUrl case final bannerUrl?)
                AppImage.network(
                  imageUrl: bannerUrl,
                  width: double.infinity,
                  height: AppSizes.promoThumbnail,
                  borderRadius: AppRadius.md.toBorderRadius,
                )
              else
                ClipRRect(
                  borderRadius: AppRadius.md.toBorderRadius,
                  child: const SizedBox(
                    width: double.infinity,
                    height: AppSizes.promoThumbnail,
                    child: PromoBackdrop(),
                  ),
                ),
              Positioned(
                top: AppSpacing.sm,
                right: AppSpacing.sm,
                child: _PhaseTag(
                  phase: phase,
                  reason: promotion.suspensionReason,
                ),
              ),
            ],
          ),
          AppSpacing.md.h,
          Text(
            promotion.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.titleSmall?.semiBold(),
          ),
          AppSpacing.xs.h,
          Text(
            '${promotion.startDate.readableDate} – '
            '${promotion.endDate.readableDate}  •  '
            '${promotion.amount.toUsd}',
            style: context.textTheme.bodySmall?.colour(
              context.colors.onSurfaceVariant,
            ),
          ),
          if (phase == PromotionPhase.expired && canRepost != null) ...[
            AppSpacing.md.h,
            AppButton(
              text: context.l10n.repostAd,
              size: ButtonSize.small,
              type: ButtonType.secondaryPrimary,
              onPressed: canRepost == true ? onRepost : null,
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

/// The phase over the image. With a suspension [reason] it gets an "i" icon,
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
      color: context.colors.mediaScrim.withValues(alpha: 0.85),
      borderRadius: AppRadius.full.toBorderRadius,
      borderColor: phase.color(context),
      borderWidth: 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            phase.label(context.l10n),
            style: context.textTheme.labelSmall?.colour(context.colors.onMedia),
          ),
          if (reason != null) ...[
            AppSpacing.xs.w,
            Icon(
              Icons.info_outline_rounded,
              size: AppSizes.iconXxs,
              color: context.colors.onMedia,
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
