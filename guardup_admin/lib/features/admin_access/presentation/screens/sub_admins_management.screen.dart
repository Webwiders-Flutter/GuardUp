import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/states/pagination.state.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '/shared/widgets/table/table_models.dart';
import '../../data/models/sub_admin.model.dart';
import '../../di/admin_access.providers.dart';
import '../controllers/sub_admin.controller.dart';
import 'sub_admin.form.dart';

/// Super admin: sub-admin accounts and the role of each.
class SubAdminsManagementScreen extends ConsumerStatefulWidget {
  static const route = '/sub-admins';

  const SubAdminsManagementScreen({super.key});

  @override
  ConsumerState<SubAdminsManagementScreen> createState() =>
      _SubAdminsManagementScreenState();
}

class _SubAdminsManagementScreenState
    extends ConsumerState<SubAdminsManagementScreen> {
  late final TextEditingController _searchController;

  ProviderListenable<AsyncValue<PaginationState<SubAdmin>>> get provider =>
      subAdminControllerProvider;
  SubAdminController get controller =>
      ref.read(subAdminControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleBlocked(SubAdmin item) async {
    final isBlocked = item.status.isBlocked;
    final result = isBlocked
        ? await AppPopup.showUnblockConfirmation(context, itemName: item.name)
        : await AppPopup.showBlockConfirmation(context, itemName: item.name);
    if (result?.action != PopupAction.confirm || !mounted) return;

    if (isBlocked) {
      await controller.reactivate(item.id);
    } else {
      await controller.deactivate(item.id);
    }
    if (!mounted) return;

    ref
        .read(provider)
        .handleResult(
          successMessage: isBlocked
              ? '${item.name} can sign in again'
              : '${item.name} is blocked',
          fallbackErrorMessage: 'Failed to update sub-admin',
        );
  }

  Future<void> _delete(SubAdmin item) async {
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: item.name,
    );
    if (result?.action != PopupAction.confirm || !mounted) return;

    await controller.deleteRecord(item.id);
    if (!mounted) return;

    ref
        .read(provider)
        .handleResult(
          successMessage: '${item.name} deleted successfully',
          fallbackErrorMessage: 'Failed to delete sub-admin',
        );
    if (!controller.lastEmailSent) {
      AppSnackbar.warning(
        'The removal email could not be sent to ${item.name}.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final asyncState = ref.watch(provider);
    final pagination = asyncState.value ?? const PaginationState<SubAdmin>();

    ref.listen(provider, (previous, next) {
      next.showErrorSnackbar(fallbackErrorMessage: 'Failed to load sub-admins');
    });

    return AdminPageBody(
      child: AdminTableBuilder<SubAdmin>(
        title: 'Sub Admins',
        subtitle: 'Admin accounts limited by the permissions of their role. Blocking one stops them signing in at once',
        tableData: pagination.items,
        searchController: _searchController,
        showSearchField: true,
        currentPage: pagination.page,
        totalEntries: pagination.total,
        rowsPerPage: pagination.pageSize,
        load: asyncState.isLoading,
        onSearch: (query) => controller.getPaginatedRecords(
          forceRefresh: true,
          search: query?.toString() ?? '',
        ),
        onRefresh: () => controller.getPaginatedRecords(forceRefresh: true),
        onPrevious: () async =>
            controller.getPaginatedRecords(page: pagination.page - 1),
        onLoadMore: () =>
            controller.getPaginatedRecords(page: pagination.page + 1),
        onPageSelected: (page) => controller.getPaginatedRecords(page: page),
        onLimitChange: (limit) =>
            controller.getPaginatedRecords(forceRefresh: true, pageSize: limit),
        columns: [
          TableColumn<SubAdmin>(
            title: '#',
            width: AppSpacing.xxxl + AppSpacing.lg,
            alignment: Alignment.center,
            cellBuilder: (item, index) => Text(
              (pagination.pageSize * (pagination.page - 1) + index + 1)
                  .toString(),
              style: context.textTheme.bodyMedium
                  ?.decreaseSize(1)
                  .medium()
                  .colour(colors.onSurfaceSecondary),
              textAlign: TextAlign.center,
            ),
          ),
          TableColumn<SubAdmin>(
            title: 'Sub Admin',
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
                (AppSpacing.xs / 2).h,
                Text(
                  item.email,
                  style: context.textTheme.bodySmall?.colour(
                    colors.onSurfaceSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          TableColumn<SubAdmin>(
            title: 'Role',
            flex: 2,
            alignment: Alignment.centerLeft,
            cellBuilder: (item, index) => AppChip(
              color: colors.info,
              title: item.adminRole?.name ?? 'No role',
              icon: Icons.admin_panel_settings_outlined,
              size: AppChipSize.small,
            ),
          ),
          TableColumn<SubAdmin>(
            title: 'Status',
            width: AppSpacing.xxxl * 3,
            alignment: Alignment.center,
            cellBuilder: (item, index) => AppChip(
              color: item.status.color(context),
              title: item.status.label(),
              size: AppChipSize.small,
            ),
          ),
          TableColumn<SubAdmin>(
            title: 'Actions',
            width: AppSpacing.xxxl * 4,
            alignment: Alignment.center,
            cellBuilder: (item, index) => Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppButton.outline(
                  icon: Icons.edit_outlined,
                  tooltip: 'Edit Sub Admin',
                  type: .primary,
                  size: .small,
                  onPressed: () => SubAdminFormScreen.showAsSidebar(
                    context: context,
                    subAdmin: item,
                  ),
                ),
                AppSpacing.sm.w,
                AppButton.outline(
                  icon: item.status.isBlocked
                      ? Icons.lock_open_outlined
                      : Icons.block_outlined,
                  tooltip: item.status.isBlocked ? 'Unblock' : 'Block',
                  type: item.status.isBlocked ? .success : .warning,
                  size: .small,
                  onPressed: () => _toggleBlocked(item),
                ),
                AppSpacing.sm.w,
                AppButton.outline(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Delete Sub Admin',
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
            onPressed: () => SubAdminFormScreen.showAsSidebar(context: context),
          ),
        ],
      ),
    );
  }
}
