import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_layout.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/inputs/app_input_label.dart';

/// One settings card: an icon, a title, a one-line description, an optional
/// [trailing] control (e.g. a switch or an Edit button) and the [child]
/// content. Every settings section is built from these so they look the same.
class SettingsPanel extends StatelessWidget {
  const SettingsPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.tooltip,
    this.accent,
    this.trailing,
    this.child,
  });

  final IconData icon;
  final String title;
  final String description;

  /// Where this group of settings is used.
  final String? tooltip;

  /// Icon colour; defaults to the primary colour.
  final Color? accent;
  final Widget? trailing;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accentColor = accent ?? colors.primary;

    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.xl,
      radius: AppRadius.lg,
      color: colors.surface,
      border: Border.all(color: colors.borderLight.withValues(alpha: 0.8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              QuickContainer(
                p: AppSpacing.sm,
                radius: AppRadius.md,
                color: accentColor.withValues(alpha: 0.12),
                child: Icon(icon, size: AppSpacing.xl, color: accentColor),
              ),
              AppSpacing.md.w,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppFieldLabel(
                      text: title,
                      tooltip: tooltip,
                      labelStyle: context.textTheme.titleMedium?.semiBold(),
                    ),
                    AppSpacing.xs.h,
                    Text(
                      description,
                      style: context.textTheme.bodySmall?.colour(
                        colors.onSurfaceSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[AppSpacing.md.w, trailing!],
            ],
          ),
          if (child != null) ...[AppSpacing.xl.h, child!],
        ],
      ),
    );
  }
}

/// A labelled input with a short help line under it.
class SettingsField extends StatelessWidget {
  const SettingsField({
    super.key,
    required this.label,
    required this.help,
    required this.child,
    this.tooltip,
    this.isRequired = true,
  });

  final String label;
  final String help;
  final Widget child;
  final bool isRequired;

  /// Where this value is used.
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(text: label, isRequired: isRequired, tooltip: tooltip),
        AppSpacing.xs.h,
        child,
        AppSpacing.xs.h,
        Text(
          help,
          style: context.textTheme.bodySmall?.colour(
            context.colors.onSurfaceSecondary,
          ),
        ),
      ],
    );
  }
}

/// Lays [children] out two per row on wide screens and one per row on narrow
/// ones. An odd last item keeps half the width.
class SettingsFieldGrid extends StatelessWidget {
  const SettingsFieldGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < AppLayout.tableCardBreakpoint) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) AppSpacing.lg.h,
                children[i],
              ],
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < children.length; i += 2) ...[
              if (i > 0) AppSpacing.xl.h,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: children[i]),
                  AppSpacing.xl.w,
                  Expanded(
                    child: i + 1 < children.length
                        ? children[i + 1]
                        : const SizedBox.shrink(),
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

/// A tinted note under a settings panel (e.g. "changes apply to new bookings").
class SettingsNote extends StatelessWidget {
  const SettingsNote({super.key, required this.text, this.accent});

  final String text;

  /// Defaults to the info colour.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accentColor = accent ?? colors.info;

    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.md,
      radius: AppRadius.md,
      color: accentColor.withValues(alpha: 0.08),
      border: Border.all(color: accentColor.withValues(alpha: 0.3)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: AppSpacing.lg,
            color: accentColor,
          ),
          AppSpacing.md.w,
          Expanded(
            child: Text(
              text,
              style: context.textTheme.bodySmall?.colour(colors.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
