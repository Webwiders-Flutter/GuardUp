import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_layout.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import 'app_detail_tile.dart';
import 'app_icon_box.dart';

/// A titled card of one topic. [items] without a value are left out; they sit
/// two to a row when there is room. A section with nothing to show is hidden.
class AppDetailSection extends StatelessWidget {
  const AppDetailSection({
    super.key,
    required this.title,
    required this.icon,
    this.subtitle,
    this.trailing,
    this.items,
    this.child,
  });

  final String title;
  final IconData icon;

  /// Only for something the title does not say, such as a count.
  final String? subtitle;
  final Widget? trailing;
  final List<DetailItem>? items;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final visibleItems = (items ?? [])
        .where((r) => r.value?.trim().isNotEmpty ?? false)
        .toList();

    if (visibleItems.isEmpty && child == null) {
      return const SizedBox.shrink();
    }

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
            spacing: AppSpacing.sm,
            children: [
              AppIconBox(icon: icon),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: title,
                    style: context.textTheme.titleSmall?.semiBold(),
                    children: [
                      if (subtitle != null && subtitle!.trim().isNotEmpty)
                        TextSpan(
                          text: '  ·  $subtitle',
                          style: context.textTheme.bodySmall?.colour(
                            colors.onSurfaceSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          if (visibleItems.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) {
                final twoUp =
                    constraints.maxWidth >= AppLayout.detailGridBreakpoint;
                final width = twoUp
                    ? (constraints.maxWidth - AppSpacing.lg) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final item in visibleItems)
                      SizedBox(
                        width: width,
                        child: AppDetailTile.fromItem(item),
                      ),
                  ],
                );
              },
            ),
          ?child,
        ],
      ),
    );
  }
}
