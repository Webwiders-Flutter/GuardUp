import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/admin_role.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '/shared/widgets/table/table_models.dart';
import '../../data/models/admin_role.model.dart';
import '../../di/admin_access.providers.dart';
import 'admin_role.form.dart';

/// Super admin: the admin roles and what each may do.
class AdminRolesManagementScreen extends ConsumerStatefulWidget {
  static const route = '/admin-roles';

  const AdminRolesManagementScreen({super.key});

  @override
  ConsumerState<AdminRolesManagementScreen> createState() =>
      _AdminRolesManagementScreenState();
}

class _AdminRolesManagementScreenState
    extends ConsumerState<AdminRolesManagementScreen> {
  late final TextEditingController _searchController;
  final ValueNotifier<String> _query = ValueNotifier('');

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _delete(AdminRole role) async {
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: role.name,
    );
    if (result?.action != PopupAction.confirm || !mounted) return;

    await ref.read(adminRoleControllerProvider.notifier).delete(role.id);
    if (!mounted) return;

    ref
        .read(adminRoleControllerProvider)
        .handleResult(
          successMessage: '${role.name} deleted successfully',
          fallbackErrorMessage: 'Failed to delete role',
        );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final asyncRoles = ref.watch(adminRoleControllerProvider);
    final controller = ref.read(adminRoleControllerProvider.notifier);

    ref.listen(adminRoleControllerProvider, (previous, next) {
      next.showErrorSnackbar(fallbackErrorMessage: 'Failed to load roles');
    });

    final roles = asyncRoles.value ?? const <AdminRole>[];

    return AdminPageBody(
      child: ValueListenableBuilder<String>(
        valueListenable: _query,
        builder: (context, query, _) {
          final needle = query.trim().toLowerCase();
          final visible = needle.isEmpty
              ? roles
              : [
                  for (final role in roles)
                    if (role.name.toLowerCase().contains(needle) ||
                        (role.description ?? '').toLowerCase().contains(needle))
                      role,
                ];

          return AdminTableBuilder<AdminRole>(
            title: 'Admin Roles',
            subtitle: 'Create roles and choose what each one may view or change, then give them to sub-admins',
            tableData: visible,
            searchController: _searchController,
            showSearchField: true,
            currentPage: 1,
            totalEntries: visible.length,
            rowsPerPage: visible.isEmpty ? 1 : visible.length,
            load: asyncRoles.isLoading,
            onSearch: (value) => _query.value = value?.toString() ?? '',
            onRefresh: controller.refresh,
            columns: [
              TableColumn<AdminRole>(
                title: '#',
                width: AppSpacing.xxxl + AppSpacing.lg,
                alignment: Alignment.center,
                cellBuilder: (item, index) => Text(
                  '${index + 1}',
                  style: context.textTheme.bodyMedium
                      ?.decreaseSize(1)
                      .medium()
                      .colour(colors.onSurfaceSecondary),
                  textAlign: TextAlign.center,
                ),
              ),
              TableColumn<AdminRole>(
                title: 'Role',
                flex: 3,
                alignment: Alignment.centerLeft,
                cellBuilder: (item, index) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      item.name,
                      style: context.textTheme.bodyMedium
                          ?.decreaseSize(1)
                          .semiBold(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if ((item.description ?? '').isNotEmpty) ...[
                      (AppSpacing.xs / 2).h,
                      Text(
                        item.description!,
                        style: context.textTheme.bodySmall?.colour(
                          colors.onSurfaceSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              TableColumn<AdminRole>(
                title: 'Access',
                flex: 2,
                alignment: Alignment.centerLeft,
                cellBuilder: (item, index) => AppChip(
                  color: item.permissions.isEmpty
                      ? colors.onSurfaceSecondary
                      : colors.info,
                  title: item.accessSummary,
                  size: AppChipSize.small,
                ),
              ),
              TableColumn<AdminRole>(
                title: 'Actions',
                width: AppSpacing.xxxl * 3,
                alignment: Alignment.center,
                cellBuilder: (item, index) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppButton.outline(
                      icon: Icons.edit_outlined,
                      tooltip: 'Edit Role',
                      type: .primary,
                      size: .small,
                      onPressed: () => AdminRoleFormScreen.showAsSidebar(
                        context: context,
                        role: item,
                      ),
                    ),
                    AppSpacing.sm.w,
                    AppButton.outline(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'Delete Role',
                      type: .danger,
                      size: .small,
                      onPressed: () => _delete(item),
                    ),
                  ],
                ),
              ),
            ],
            actions: [
              AppButton(
                text: 'Add',
                leading: Icon(
                  Icons.add_rounded,
                  size: AppSpacing.lg,
                  color: colors.onPrimary,
                ),
                size: ButtonSize.normal,
                fullWidth: false,
                onPressed: () =>
                    AdminRoleFormScreen.showAsSidebar(context: context),
              ),
            ],
          );
        },
      ),
    );
  }
}
