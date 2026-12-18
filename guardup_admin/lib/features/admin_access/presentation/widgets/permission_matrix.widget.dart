import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/models/selectable_item.model.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/inputs/app_selectable_chip.dart';
import '/shared/widgets/sections/app_icon_box.dart';
import '../../data/models/permission.model.dart';
import '../controllers/permission_selection.controller.dart';

/// Every resource of the panel with a chip per action: what a role may do.
class PermissionMatrix extends StatelessWidget {
  const PermissionMatrix({super.key, required this.controller});

  final PermissionSelectionController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            AppButton.outline(
              text: 'Select all',
              size: ButtonSize.small,
              fullWidth: false,
              onPressed: () => controller.setAll(selected: true),
            ),
            AppSpacing.sm.w,
            AppButton.outline(
              text: 'Clear all',
              type: ButtonType.danger,
              size: ButtonSize.small,
              fullWidth: false,
              onPressed: () => controller.setAll(selected: false),
            ),
          ],
        ),
        AppSpacing.md.h,
        for (final resource in PermissionResource.values) ...[
          _ResourceRow(resource: resource, controller: controller),
          AppSpacing.sm.h,
        ],
      ],
    );
  }
}

class _ResourceRow extends StatelessWidget {
  const _ResourceRow({required this.resource, required this.controller});

  final PermissionResource resource;
  final PermissionSelectionController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final hasAny = controller.hasAny(resource);
        final hasAll = controller.hasAll(resource);

        return QuickContainer(
          p: AppSpacing.md,
          radius: AppRadius.md,
          color: colors.surface,
          border: Border.all(
            color: hasAny
                ? colors.primary.withValues(alpha: 0.5)
                : colors.borderLight.withValues(alpha: 0.8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppIconBox(icon: resource.icon),
                  AppSpacing.md.w,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          resource.label,
                          style: context.textTheme.bodyMedium?.semiBold(),
                        ),
                        Text(
                          resource.description,
                          style: context.textTheme.bodySmall?.colour(
                            colors.onSurfaceSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (resource.actions.length > 1)
                    AppButton.outline(
                      text: hasAll ? 'Clear' : 'All',
                      size: ButtonSize.small,
                      fullWidth: false,
                      type: hasAll ? ButtonType.danger : ButtonType.primary,
                      onPressed: () =>
                          controller.setResource(resource, selected: !hasAll),
                    ),
                ],
              ),
              AppSpacing.sm.h,
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final action in resource.actions)
                    AppSelectableChip<Permission, String>(
                      item: SelectableItem(
                        id: Permission(resource: resource, action: action),
                        data: action.label,
                      ),
                      controller: controller,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      icon: Icon(action.icon, size: AppSpacing.lg),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
