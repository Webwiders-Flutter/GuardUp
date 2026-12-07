import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_layout.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/buttons/app_icon_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/app_icon_box.dart';

/// Layout of every details view: the content scrolls, while the actions on the
/// record stay pinned to the bottom.
class AppDetailPage extends StatelessWidget {
  const AppDetailPage({
    super.key,
    required this.children,
    this.actions = const [],
    this.actionsNote,
  });

  final List<Widget> children;
  final List<Widget> actions;

  /// What the admin should know before acting, e.g. "2 of 3 documents
  /// approved". Shown beside [actions].
  final String? actionsNote;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final note = actionsNote;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView.separated(
            padding: AppSpacing.lg.allPadding,
            itemCount: children.length,
            separatorBuilder: (_, _) => AppSpacing.md.h,
            itemBuilder: (_, index) => children[index],
          ),
        ),
        if (actions.isNotEmpty || note != null)
          QuickContainer(
            px: AppSpacing.lg,
            py: AppSpacing.md,
            color: colors.surface,
            border: Border(top: BorderSide(color: colors.borderLight)),
            child: Row(
              spacing: AppSpacing.md,
              children: [
                Expanded(
                  child: note == null
                      ? const SizedBox.shrink()
                      : Row(
                          spacing: AppSpacing.sm,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: AppLayout.iconSm,
                              color: colors.onSurfaceSecondary,
                            ),
                            Flexible(
                              child: Text(
                                note,
                                style: context.textTheme.bodySmall?.colour(
                                  colors.onSurfaceSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
                if (actions.isNotEmpty)
                  Expanded(
                    flex: 2,
                    child: Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      alignment: WrapAlignment.end,
                      children: actions,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A key fact shown large under a details header.
typedef DetailStat = ({String label, String value, IconData icon});

/// First card of a details view: who or what it is, its state, anything that
/// needs attention, the way to related records and the key facts. Facts shown
/// here are not repeated in the sections below.
class AppDetailHeader extends StatelessWidget {
  const AppDetailHeader({
    super.key,
    required this.title,
    this.leading,
    this.copyValue,
    this.chips = const [],
    this.meta,
    this.contacts = const [],
    this.notes = const [],
    this.links = const [],
    this.stats = const [],
  });

  final String title;
  final Widget? leading;

  /// Adds a copy button beside the title (an id or reference number).
  final String? copyValue;
  final List<Widget> chips;

  /// One quiet line under the title: dates and other minor facts.
  final String? meta;

  /// Phone, email and similar, as [AppDetailContact]s.
  final List<Widget> contacts;

  /// Warnings such as a rejection reason.
  final List<Widget> notes;

  /// Buttons to related records, as [AppDetailLink]s. Shown top right.
  final List<Widget> links;
  final List<DetailStat> stats;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return QuickContainer(
      p: AppSpacing.lg,
      radius: AppRadius.lg,
      color: colors.surface,
      border: Border.all(color: colors.borderLight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final wide =
                  constraints.maxWidth >= AppLayout.detailColumnsBreakpoint;
              final identity = Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.lg,
                children: [
                  ?leading,
                  Expanded(child: _identity(context)),
                ],
              );
              if (links.isEmpty) return identity;

              final related = Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                alignment: wide ? WrapAlignment.end : WrapAlignment.start,
                children: links,
              );
              return wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: AppSpacing.md,
                      children: [
                        Expanded(child: identity),
                        // Only as wide as the buttons, up to this share.
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * 0.4,
                          ),
                          child: related,
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.md,
                      children: [identity, related],
                    );
            },
          ),
          ...notes,
          if (stats.isNotEmpty) ...[
            Divider(height: 1, color: colors.borderLight),
            _Stats(stats: stats),
          ],
        ],
      ),
    );
  }

  Widget _identity(BuildContext context) {
    final copy = copyValue;
    final line = meta ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(title, style: context.textTheme.titleLarge?.bold()),
            if (copy != null)
              AppIconButton(
                icon: Icons.copy_rounded,
                tooltip: 'Copy ID',
                variant: AppIconButtonVariant.ghost,
                size: AppIconButtonSize.small,
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: copy));
                  AppSnackbar.show(
                    message: 'Copied to clipboard',
                    type: SnackbarType.success,
                  );
                },
              ),
            ...chips,
          ],
        ),
        if (line.isNotEmpty)
          Text(
            line,
            style: context.textTheme.bodySmall?.colour(
              context.colors.onSurfaceSecondary,
            ),
          ),
        if (contacts.isNotEmpty)
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: contacts,
          ),
      ],
    );
  }
}

/// The key facts, side by side with equal width.
class _Stats extends StatelessWidget {
  const _Stats({required this.stats});

  final List<DetailStat> stats;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= AppLayout.detailGridBreakpoint
            ? stats.length
            : 2;
        final width =
            (constraints.maxWidth - AppSpacing.md * (columns - 1)) / columns;

        return Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.md,
          children: [
            for (final stat in stats)
              SizedBox(
                width: width,
                child: Row(
                  spacing: AppSpacing.md,
                  children: [
                    AppIconBox(icon: stat.icon),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stat.value,
                            style: context.textTheme.titleMedium?.bold(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            stat.label,
                            style: context.textTheme.bodySmall?.colour(
                              colors.onSurfaceSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A phone number, email or similar that opens the matching app.
class AppDetailContact extends StatelessWidget {
  const AppDetailContact({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return InkWell(
      onTap: onPressed,
      borderRadius: AppRadius.fullRadius,
      child: QuickContainer(
        px: AppSpacing.md,
        py: AppSpacing.xs,
        radius: AppRadius.full,
        color: colors.backgroundLight,
        border: Border.all(color: colors.borderLight),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            Icon(icon, size: AppLayout.iconSm, color: colors.primary),
            Text(label, style: context.textTheme.bodySmall?.medium()),
          ],
        ),
      ),
    );
  }
}

/// A small button that leads somewhere (a related record or the map). It never
/// changes data.
class AppDetailLink extends StatelessWidget {
  const AppDetailLink({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return AppButton(
      text: label,
      leading: Icon(icon, size: AppLayout.iconSm),
      type: ButtonType.text,
      backgroundColor: colors.primary.withValues(alpha: 0.12),
      foregroundColor: colors.primary,
      size: ButtonSize.small,
      fullWidth: false,
      onPressed: onPressed,
    );
  }
}

/// Two sections side by side, stacked when there is not room for both.
class AppDetailColumns extends StatelessWidget {
  const AppDetailColumns({
    super.key,
    required this.first,
    required this.second,
  });

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          constraints.maxWidth < AppLayout.detailColumnsBreakpoint
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [first, second],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.md,
              children: [
                Expanded(child: first),
                Expanded(child: second),
              ],
            ),
    );
  }
}
