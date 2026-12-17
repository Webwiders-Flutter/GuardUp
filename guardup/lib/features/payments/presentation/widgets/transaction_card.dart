import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/booking/booking.dart';
import '/features/promotions/promotions.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/enums/transaction_reference_type.enum.dart';
import '../../data/models/transaction.model.dart';
import '../screens/membership_plans.screen.dart';

/// Luxury transaction row card matching GuardUp architectural standards.
///
/// Displays amount, title, timestamp, transaction ID (copyable), gateway info,
/// status, and redirects to the referenced booking, promotion, or membership
/// when tapped (unless a custom [onTap] is provided).
class TransactionCard extends StatelessWidget {
  final TransactionModel transaction;
  final VoidCallback? onTap;
  final bool inWrapperCard;

  const TransactionCard({
    super.key,
    required this.transaction,
    this.onTap,
    this.inWrapperCard = false,
  });

  const TransactionCard.card({super.key, required this.transaction, this.onTap})
    : inWrapperCard = true;

  VoidCallback? _resolveTap(BuildContext context) {
    if (onTap != null) return onTap;
    final refId = transaction.referenceId?.trim() ?? '';
    return switch (transaction.referenceType) {
      TransactionReferenceType.booking when refId.isNotEmpty =>
        () => context.push(BookingDetailScreen.routeFor(refId)),
      TransactionReferenceType.promotion => () => context.push(
        PromotionsScreen.route,
        extra: PromotionTab.current,
      ),
      TransactionReferenceType.membership => () => context.push(
        '${MembershipPlansScreen.route}?mode=upgrade',
      ),
      _ => null,
    };
  }

  void _copyId(BuildContext context) {
    Clipboard.setData(ClipboardData(text: transaction.id));
    AppSnackbar.show(
      context: context,
      type: SnackbarType.info,
      title: 'Transaction ID',
      message: 'Copied to clipboard',
    );
  }

  String? get _gatewayLine {
    final parts = [
      if (transaction.gateway?.trim().isNotEmpty == true)
        transaction.gateway!.trim(),
      if (transaction.gatewayId?.trim().isNotEmpty == true)
        transaction.gatewayId!.trim(),
    ];
    return parts.isEmpty ? null : parts.join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    final isCredit = transaction.type.isCredit;
    final iconCardBgColor = isCredit
        ? context.colors.successContainer
        : context.colors.errorContainer;
    final iconColor = isCredit ? context.colors.success : context.colors.error;
    final resolvedTap = _resolveTap(context);
    final gatewayLine = _gatewayLine;

    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        QuickContainer(
          w: 42,
          h: 42,
          shape: QuickContainerShape.circle,
          color: iconCardBgColor,
          alignment: Alignment.center,
          borderColor: iconCardBgColor,
          child: Icon(
            transaction.type.icon,
            color: iconColor,
            size: AppSizes.iconMd,
          ),
        ),
        AppSpacing.md.w,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                transaction.title,
                style: context.textTheme.titleSmall?.bold(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              AppSpacing.xxs.h,
              Text(
                transaction.dateTime.formattedDateTime,
                style: context.textTheme.labelSmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (gatewayLine != null) ...[
                AppSpacing.xxs.h,
                Text(
                  gatewayLine,
                  style: context.textTheme.labelSmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              AppSpacing.xxs.h,
              GestureDetector(
                onTap: () => _copyId(context),
                behavior: HitTestBehavior.opaque,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'ID: ${transaction.id}',
                        style: context.textTheme.labelSmall?.colour(
                          context.colors.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    AppSpacing.xs.w,
                    Icon(
                      Icons.copy_rounded,
                      size: AppSizes.iconXs,
                      color: context.colors.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        AppSpacing.sm.w,
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${transaction.type.prefix}${transaction.amount.toUsd}',
              style: context.textTheme.titleSmall?.bold().colour(iconColor),
            ),
            AppSpacing.xxs.h,
            Text(
              transaction.status.label,
              style: context.textTheme.labelSmall?.colour(
                transaction.status.color(context),
              ),
            ),
            if (resolvedTap != null) ...[
              AppSpacing.xs.h,
              Icon(
                Icons.chevron_right_rounded,
                size: AppSizes.iconSm,
                color: context.colors.onSurfaceVariant,
              ),
            ],
          ],
        ),
      ],
    );

    if (inWrapperCard) {
      return WrapperCard(
        onTap: resolvedTap,
        padding: AppSpacing.lg.allPadding,
        child: content,
      );
    }

    return InkWell(
      onTap: resolvedTap,
      borderRadius: AppRadius.md.toBorderRadius,
      splashColor: context.colors.primary.withValues(alpha: 0.08),
      highlightColor: context.colors.transparent,
      child: Padding(
        padding: context.horizontalEdgeInsets + AppSpacing.sm.yPadding,
        child: content,
      ),
    );
  }
}
