import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/services/data/models/service.model.dart';
import '/features/services/di/services.providers.dart';
import '/shared/states/pagination.state.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_file_viewer.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '/shared/widgets/table/table_models.dart';
import '../controllers/services.controller.dart';
import 'service.form.dart';
import '/shared/widgets/table/active_filter_chips.dart';

class ServicesManagementScreen extends ConsumerStatefulWidget {
  /// Route path of this screen.
  static const route = '/services';

  const ServicesManagementScreen({super.key});

  @override
  ConsumerState<ServicesManagementScreen> createState() =>
      _ServicesManagementScreenState();
}

class _ServicesManagementScreenState
    extends ConsumerState<ServicesManagementScreen> {
  late final TextEditingController _searchController;
  late final ValueNotifier<List<ServiceModel>> _selectedItemsNotifier;

  ProviderListenable<AsyncValue<PaginationState<ServiceModel>>> get provider =>
      servicesControllerProvider;
  ServicesController get controller =>
      ref.read(servicesControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _selectedItemsNotifier = ValueNotifier<List<ServiceModel>>([]);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _selectedItemsNotifier.dispose();
    super.dispose();
  }

  Future<void> _openServiceForm({ServiceModel? item}) async {
    await ServiceFormScreen.showAsSidebar(context: context, service: item);
  }

  Future<void> _onDeleteServices() async {
    final items = _selectedItemsNotifier.value;
    if (items.isEmpty) return;

    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: '${items.length} Service${items.length > 1 ? 's' : ''}',
    );

    if (result?.action == PopupAction.confirm && mounted) {
      await controller.deleteRecords(items);
      _selectedItemsNotifier.value = [];

      if (mounted) {
        ref
            .read(provider)
            .handleResult(
              successMessage: 'Selected services deleted',
              fallbackErrorMessage: 'Failed to delete selected services',
            );
      }
    }
  }

  Future<void> _onDeleteService(ServiceModel item) async {
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: item.name,
    );

    if (result?.action == PopupAction.confirm && mounted) {
      await controller.deleteRecord(item);

      if (mounted) {
        ref
            .read(provider)
            .handleResult(
              successMessage: '${item.name} deleted successfully',
              fallbackErrorMessage: 'Failed to delete service',
            );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final canCreate = ref.can(
      PermissionResource.services,
      PermissionAction.create,
    );
    final canUpdate = ref.can(
      PermissionResource.services,
      PermissionAction.update,
    );
    final canDelete = ref.can(
      PermissionResource.services,
      PermissionAction.delete,
    );
    final asyncState = ref.watch(provider);
    final paginationState =
        asyncState.value ?? const PaginationState<ServiceModel>();

    ref.listen(provider, (previous, next) {
      next.showErrorSnackbar(fallbackErrorMessage: 'Failed to load services');
    });

    final columns = <TableColumn<ServiceModel>>[
      TableColumn<ServiceModel>(
        title: '#',
        width: AppSpacing.xxxl + AppSpacing.lg,
        alignment: Alignment.center,
        cellBuilder: (item, index) {
          return Text(
            (paginationState.pageSize * (paginationState.page - 1) + index + 1)
                .toString(),
            style: context.textTheme.bodyMedium
                ?.decreaseSize(1)
                .medium()
                .colour(colors.onSurfaceSecondary),
            textAlign: TextAlign.center,
          );
        },
      ),
      TableColumn<ServiceModel>(
        title: 'Icon',
        width: AppSpacing.xxxl * 2,
        alignment: Alignment.center,
        cellBuilder: (item, index) {
          final iconUrl = item.iconUrl ?? '';
          return AppImage.network(
            key: ValueKey('${item.id}_${iconUrl}_${item.updatedAt}'),
            imageUrl: iconUrl,
            width: 40,
            height: 40,
            borderRadius: AppRadius.smRadius,
            fit: BoxFit.contain,
            onTap: iconUrl.isEmpty
                ? null
                : () => AppFileViewer.show(
                    context: context,
                    title: 'Icon Preview',
                    fileUrl: iconUrl,
                  ),
            errorWidget: QuickContainer(
              w: 40,
              h: 40,
              radius: AppRadius.sm,
              color: colors.primary.withValues(alpha: 0.08),
              alignment: Alignment.center,
              child: Icon(
                Icons.shield_outlined,
                size: 20,
                color: colors.primary,
              ),
            ),
          );
        },
      ),
      TableColumn<ServiceModel>(
        title: 'Service Name & Details',
        flex: 3,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                item.name,
                style: context.textTheme.bodyMedium?.decreaseSize(1).semiBold(),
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
          );
        },
      ),
      TableColumn<ServiceModel>(
        title: 'Status',
        width: (AppSpacing.xxxl * 3),
        alignment: Alignment.center,
        cellBuilder: (item, index) {
          return AppChip(
            color: item.isActive ? colors.success : colors.error,
            title: item.isActive ? 'Active' : 'Inactive',
            size: AppChipSize.small,
          );
        },
      ),
      TableColumn<ServiceModel>(
        title: 'Actions',
        width: (AppSpacing.xxxl * 5),
        alignment: Alignment.center,
        cellBuilder: (item, index) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform.scale(
                scale: 0.7,
                child: Switch.adaptive(
                  value: item.isActive,
                  activeTrackColor: colors.primary,
                  onChanged: canUpdate
                      ? (value) async {
                          await controller.toggleActiveStatus(item.id, value);
                        }
                      : null,
                ),
              ),
              if (canUpdate) ...[
                AppSpacing.sm.w,
                AppButton.outline(
                  icon: Icons.edit_outlined,
                  tooltip: 'Edit Service',
                  type: .primary,
                  size: .small,
                  onPressed: () => _openServiceForm(item: item),
                ),
              ],
              if (canDelete) ...[
                AppSpacing.sm.w,
                AppButton.outline(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Delete Service',
                  type: .danger,
                  size: .small,
                  onPressed: () => _onDeleteService(item),
                ),
              ],
            ],
          );
        },
      ),
    ];

    return AdminPageBody(
      child: AdminTableBuilder<ServiceModel>(
        title: 'Protection Services',
        subtitle:
            'Manage executive security service offerings and catalog status',
        columns: columns,
        tableData: paginationState.items,
        searchController: _searchController,
        showSearchField: true,
        currentPage: paginationState.page,
        totalEntries: paginationState.total,
        rowsPerPage: paginationState.pageSize,
        showCheckbox: canDelete,
        selectedItemsNotifier: _selectedItemsNotifier,
        selectionActions: [
          AppButton(
            text: 'Delete',
            leading: Icon(
              Icons.delete_outline_rounded,
              size: AppSpacing.md + 2,
            ),
            size: ButtonSize.small,
            type: ButtonType.danger,
            fullWidth: false,
            onPressed: _onDeleteServices,
          ),
        ],
        onReorder: canUpdate
            ? (oldIndex, newIndex) async {
                controller.reorderRecords(
                  paginationState.items[oldIndex].id,
                  oldIndex,
                  newIndex,
                );
              }
            : null,
        load: asyncState.isLoading,
        activeFilter: controller.filters.isActive,
        filterChips: ActiveFilterChips.list(),
        onFilterChanged: (filter) => controller.getPaginatedRecords(
          forceRefresh: true,
          filters: controller.filters.copyWith(isActive: filter),
        ),
        onSearch: (query) {
          controller.getPaginatedRecords(
            forceRefresh: true,
            search: query?.toString(),
          );
        },
        onRefresh: () async {
          await controller.getPaginatedRecords(forceRefresh: true);
        },
        onPrevious: () async {
          await controller.getPaginatedRecords(page: paginationState.page - 1);
        },
        onLoadMore: () async {
          await controller.getPaginatedRecords(page: paginationState.page + 1);
        },
        onPageSelected: (page) async {
          await controller.getPaginatedRecords(page: page);
        },
        onLimitChange: (limit) {
          controller.getPaginatedRecords(forceRefresh: true, pageSize: limit);
        },
        actions: [
          if (canCreate)
            AppButton(
              text: 'Add',
              leading: Icon(
                Icons.add_rounded,
                size: AppSpacing.lg,
                color: colors.onPrimary,
              ),
              size: ButtonSize.normal,
              fullWidth: false,
              onPressed: () => _openServiceForm(),
            ),
        ],
      ),
    );
  }
}
