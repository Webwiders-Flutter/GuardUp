import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/extensions/user_document.extension.dart';

/// Displays an expiry warning or expired alert banner for an owner's documents.
///
/// - [DocumentExpiryAlertLevel.expiringSoon]: warning-styled banner with a
///   dismiss (`Icons.close_rounded`) icon.
/// - [DocumentExpiryAlertLevel.expired]: error/red-styled banner with no
///   dismiss icon.
class DocumentExpiryBanner extends StatefulWidget {
  const DocumentExpiryBanner({
    super.key,
    required this.alert,
    this.onTap,
    this.padding,
  });

  final DocumentExpiryAlert alert;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  State<DocumentExpiryBanner> createState() => _DocumentExpiryBannerState();
}

class _DocumentExpiryBannerState extends State<DocumentExpiryBanner> {
  final ValueNotifier<bool> _dismissedNotifier = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _dismissedNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.alert.level;
    if (level == DocumentExpiryAlertLevel.none) {
      return const SizedBox.shrink();
    }

    final colors = context.colors;
    final l10n = context.l10n;
    final count = widget.alert.count;
    final (
      Color accentColor,
      IconData icon,
      String title,
      String message,
      bool dismissible,
    ) = switch (level) {
      DocumentExpiryAlertLevel.resubmitRejected => (
        colors.error,
        Icons.error_outline_rounded,
        l10n.documentResubmitRejectedBannerTitle,
        l10n.documentResubmitRejectedBannerMessage(count),
        false,
      ),
      DocumentExpiryAlertLevel.expired => (
        colors.error,
        Icons.error_outline_rounded,
        l10n.documentExpiredBannerTitle,
        l10n.documentExpiredBannerMessage(count),
        false,
      ),
      DocumentExpiryAlertLevel.expiringSoon => (
        colors.warning,
        Icons.warning_amber_rounded,
        l10n.documentExpiringBannerTitle,
        l10n.documentExpiringBannerMessage(count),
        true,
      ),
      DocumentExpiryAlertLevel.resubmitted => (
        colors.primary,
        Icons.hourglass_top_rounded,
        l10n.documentResubmittedBannerTitle,
        l10n.documentResubmittedBannerMessage(count),
        true,
      ),
      DocumentExpiryAlertLevel.none => (
        colors.transparent,
        Icons.info_outline_rounded,
        '',
        '',
        true,
      ),
    };

    return ValueListenableBuilder<bool>(
      valueListenable: _dismissedNotifier,
      builder: (context, dismissed, _) {
        if (dismissible && dismissed) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: widget.padding ?? context.horizontalEdgeInsets,
          child: QuickContainer(
            onTap: widget.onTap,
            px: AppSpacing.md,
            py: AppSpacing.sm + AppSpacing.xs,
            radius: AppRadius.md,
            color: accentColor.withValues(alpha: 0.1),
            border: Border.all(color: accentColor.withValues(alpha: 0.35)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: accentColor, size: AppSizes.iconMd),
                AppSpacing.sm.w,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: context.textTheme.bodyMedium?.semiBold().colour(
                          accentColor,
                        ),
                      ),
                      AppSpacing.xs.h,
                      Text(
                        message,
                        style: context.textTheme.bodySmall?.colour(
                          colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (dismissible) ...[
                  AppSpacing.xs.w,
                  InkWell(
                    onTap: () => _dismissedNotifier.value = true,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    child: Padding(
                      padding: AppSpacing.xs.allPadding,
                      child: Icon(
                        Icons.close_rounded,
                        color: accentColor,
                        size: AppSizes.iconSm,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
