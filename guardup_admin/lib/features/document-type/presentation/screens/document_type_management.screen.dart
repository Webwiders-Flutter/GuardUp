import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '/core/constants/app_spacing.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/document-type/data/models/document_type.model.dart';
import '/features/document-type/di/document_type.providers.dart';
import '/shared/states/pagination.state.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '/shared/widgets/table/table_models.dart';
import '../controllers/document_type.controller.dart';
import 'document_type.form.dart';
import '../models/document_type.filter_chips.dart';

class DocumentTypeManagementScreen extends ConsumerStatefulWidget {
  /// Route path of this screen.
  static const route = '/document-types';

  const DocumentTypeManagementScreen({super.key});

  @override
  ConsumerState<DocumentTypeManagementScreen> createState() =>
      _DocumentTypeManagementScreenState();
}

class _DocumentTypeManagementScreenState
    extends ConsumerState<DocumentTypeManagementScreen> {
  late final TextEditingController _searchController;
  late final ValueNotifier<List<DocumentTypeModel>> _selectedItemsNotifier;

  ProviderListenable<AsyncValue<PaginationState<DocumentTypeModel>>>
  get provider => documentTypeControllerProvider;
  DocumentTypeController get controller =>
      ref.read(documentTypeControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _selectedItemsNotifier = ValueNotifier<List<DocumentTypeModel>>([]);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _selectedItemsNotifier.dispose();
    super.dispose();
  }

  Future<void> _openDocumentTypeForm({DocumentTypeModel? item}) async {
    await DocumentTypeFormScreen.showAsSidebar(
      context: context,
      documentType: item,
      initialTargetRole: controller.filters.targetRole,
    );
  }

  Future<void> _onDeleteDocumentTypes() async {
    final items = _selectedItemsNotifier.value;
    if (items.isEmpty) return;

    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName:
          '${items.length} Document Type${items.length > 1 ? 's' : ''}',
    );

    if (result?.action == PopupAction.confirm && mounted) {
      await controller.deleteRecords(items);
      _selectedItemsNotifier.value = [];

      if (mounted) {
        ref
            .read(provider)
            .handleResult(
              successMessage: 'Selected document types deleted',
              fallbackErrorMessage: 'Failed to delete selected document types',
            );
      }
    }
  }

  Future<void> _onDeleteDocumentType(DocumentTypeModel item) async {
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: item.name,
    );

    if (result?.action == PopupAction.confirm && mounted) {
      await controller.deleteRecord(item.id);

      if (mounted) {
        ref
            .read(provider)
            .handleResult(
              successMessage: '${item.name} deleted successfully',
              fallbackErrorMessage: 'Failed to delete document type',
            );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final asyncState = ref.watch(provider);
    final canCreate = ref.can(
      PermissionResource.documentTypes,
      PermissionAction.create,
    );
    final canUpdate = ref.can(
      PermissionResource.documentTypes,
      PermissionAction.update,
    );
    final canDelete = ref.can(
      PermissionResource.documentTypes,
      PermissionAction.delete,
    );
    final paginationState =
        asyncState.value ?? const PaginationState<DocumentTypeModel>();

    ref.listen(provider, (previous, next) {
      next.showErrorSnackbar(
        fallbackErrorMessage: 'Failed to load document types',
      );
    });

    final columns = <TableColumn<DocumentTypeModel>>[
      TableColumn<DocumentTypeModel>(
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
      TableColumn<DocumentTypeModel>(
        title: 'Document Name & Details',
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
      TableColumn<DocumentTypeModel>(
        title: 'Required for',
        width: (AppSpacing.xxxl * 3) + AppSpacing.xl,
        alignment: Alignment.center,
        cellBuilder: (item, index) {
          final role = item.targetRole;
          return AppChip(
            color: role.color(context),
            title: role.label(),
            icon: role.icon,
            size: AppChipSize.small,
          );
        },
      ),
      TableColumn<DocumentTypeModel>(
        title: 'Requirement',
        width: (AppSpacing.xxxl * 3),
        alignment: Alignment.center,
        cellBuilder: (item, index) {
          return Tooltip(
            message: item.isRequired ? 'Mark as optional' : 'Mark as required',
            child: AppChip(
              color: item.isRequired ? colors.error : colors.info,
              title: item.isRequired ? 'Required' : 'Optional',
              size: AppChipSize.small,
              onTap: canUpdate
                  ? () => controller.toggleRequired(item.id, !item.isRequired)
                  : null,
            ),
          );
        },
      ),
      TableColumn<DocumentTypeModel>(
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
                  tooltip: 'Edit Document Type',
                  type: .primary,
                  size: .small,
                  onPressed: () => _openDocumentTypeForm(item: item),
                ),
              ],
              if (canDelete) ...[
                AppSpacing.sm.w,
                AppButton.outline(
                  icon: Icons.delete_outline_rounded,
                  tooltip: 'Delete Document Type',
                  type: .danger,
                  size: .small,
                  onPressed: () => _onDeleteDocumentType(item),
                ),
              ],
            ],
          );
        },
      ),
    ];

    return AdminPageBody(
      child: AdminTableBuilder<DocumentTypeModel>(
        title: 'Document Types',
        subtitle: 'Manage verification documents required from customers, bodyguards and companies',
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
            onPressed: _onDeleteDocumentTypes,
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
        activeFilter: controller.filters.targetRole,
        filterChips: DocumentTypeFilterChips.list(),
        onFilterChanged: (filter) => controller.getPaginatedRecords(
          forceRefresh: true,
          filters: controller.filters.copyWith(targetRole: filter),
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
              onPressed: () => _openDocumentTypeForm(),
            ),
        ],
      ),
    );
  }
}
