import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/assistant_badge.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/sections/app_metric_card.dart';
import '../../data/models/assistant_block.model.dart';
import '../assistant_navigator.dart';

/// Renders one [AssistantBlock].
class AssistantBlockCard extends StatelessWidget {
  const AssistantBlockCard({super.key, required this.block});

  final AssistantBlock block;

  @override
  Widget build(BuildContext context) => switch (block) {
    AssistantStatsBlock(:final title, :final items) => _CardShell(
      title: title,
      child: _Stats(items: items),
    ),
    AssistantRecordsBlock(
      :final title,
      :final items,
      :final total,
      :final destination,
    ) =>
      _CardShell(
        title: title,
        caption: total > items.length
            ? context.l10n.askGuardUpShowingCount(items.length, total)
            : null,
        actionLabel: context.l10n.askGuardUpViewAll,
        destination: destination,
        child: Column(
          children: [for (final item in items) _RecordRow(record: item)],
        ),
      ),
    AssistantDetailsBlock(
      :final title,
      :final subtitle,
      :final badge,
      :final fields,
      :final destination,
    ) =>
      _CardShell(
        title: title,
        caption: subtitle,
        badge: badge,
        actionLabel: context.l10n.askGuardUpOpen,
        destination: destination,
        child: Column(
          children: [for (final field in fields) _FieldRow(field: field)],
        ),
      ),
    AssistantLinkBlock(:final title, :final description, :final destination) =>
      _CardShell(
        title: title,
        caption: description,
        actionLabel: context.l10n.askGuardUpOpen,
        destination: destination,
      ),
    AssistantNoticeBlock(
      :final title,
      :final description,
      :final destination,
    ) =>
      _CardShell(
        title: title,
        caption: description,
        accent: context.colors.warning,
        actionLabel: context.l10n.askGuardUpOpenSettings,
        destination: destination,
      ),
    AssistantUnknownBlock() => const SizedBox.shrink(),
  };
}

/// Title, optional badge, content and an optional button that opens a page.
class _CardShell extends StatelessWidget {
  const _CardShell({
    required this.title,
    this.caption,
    this.badge,
    this.child,
    this.actionLabel,
    this.destination,
    this.accent,
  });

  /// Marks a warning card with this color and an icon.
  final Color? accent;
  final String title;
  final String? caption;
  final AssistantBadge? badge;
  final Widget? child;
  final String? actionLabel;
  final AssistantDestination? destination;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final onOpen = AssistantNavigator.opener(context, destination);

    return QuickContainer(
      p: AppSpacing.lg,
      radius: AppRadius.lg,
      color: colors.surface,
      border: Border.all(color: accent ?? colors.borderLight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (accent != null) ...[
                Icon(Icons.warning_amber_rounded, color: accent),
                AppSpacing.sm.w,
              ],
              Expanded(
                child: Text(
                  title,
                  style: context.textTheme.titleSmall?.semiBold().colour(
                    colors.onSurface,
                  ),
                ),
              ),
              if (badge != null) _Badge(badge: badge!),
            ],
          ),
          if (caption != null) ...[
            AppSpacing.xs.h,
            Text(
              caption!,
              style: context.textTheme.bodySmall?.colour(
                colors.onSurfaceSecondary,
              ),
            ),
          ],
          if (child != null) ...[AppSpacing.md.h, child!],
          if (onOpen != null && actionLabel != null) ...[
            AppSpacing.md.h,
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                text: actionLabel,
                type: ButtonType.secondaryPrimary,
                size: ButtonSize.small,
                fullWidth: false,
                onPressed: onOpen,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.items});

  final List<AssistantStat> items;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      for (final item in items)
        AppMetricCard(
          label: item.label,
          value: item.value,
          color: context.colors.primary,
          onTap: AssistantNavigator.opener(context, item.destination),
        ),
    ],
  );
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({required this.record});

  final AssistantRecord record;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final onOpen = AssistantNavigator.opener(context, record.destination);

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onOpen,
        borderRadius: AppRadius.smRadius,
        child: Padding(
          padding: AppSpacing.sm.allPadding,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.title,
                      style: context.textTheme.bodyMedium?.semiBold().colour(
                        colors.onSurface,
                      ),
                    ),
                    if (record.subtitle != null)
                      Text(
                        record.subtitle!,
                        style: context.textTheme.bodySmall?.colour(
                          colors.onSurfaceSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              if (record.badge != null) ...[
                AppSpacing.sm.w,
                _Badge(badge: record.badge!),
              ],
              if (onOpen != null) ...[
                AppSpacing.xs.w,
                Icon(
                  Icons.chevron_right_rounded,
                  color: colors.onSurfaceSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.field});

  final AssistantField field;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: AppSpacing.xs.yPadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              field.label,
              style: context.textTheme.bodySmall?.colour(
                colors.onSurfaceSecondary,
              ),
            ),
          ),
          AppSpacing.md.w,
          Expanded(
            child: Text(
              field.value,
              textAlign: TextAlign.end,
              style: context.textTheme.bodySmall?.semiBold().colour(
                colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.badge});

  final AssistantBadge badge;

  @override
  Widget build(BuildContext context) {
    final display = badge.display(context);
    if (display == null) return const SizedBox.shrink();
    return AppChip(color: display.color, title: display.label);
  }
}
