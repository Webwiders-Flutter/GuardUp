import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/utils/validators.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_input_label.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '../../data/models/admin_role.model.dart';
import '../../di/admin_access.providers.dart';
import '../controllers/admin_role.controller.dart';
import '../controllers/permission_selection.controller.dart';
import '../widgets/permission_matrix.widget.dart';

/// Create / edit form of an admin role, opened in a side panel.
class AdminRoleFormScreen extends ConsumerStatefulWidget {
  const AdminRoleFormScreen({super.key, this.role});

  final AdminRole? role;

  static Future<bool?> showAsSidebar({
    required BuildContext context,
    AdminRole? role,
  }) {
    final formKey = GlobalKey<AdminRoleFormScreenState>();
    final isEditing = role != null;

    return AppSidePanel.show<bool>(
      context: context,
      title: isEditing ? 'Edit Role' : 'Add Role',
      subtitle: isEditing
          ? 'Change what this role may view or change. Sub-admins with the role are updated at once'
          : 'Choose what sub-admins with this role may view or change',
      body: AdminRoleFormScreen(key: formKey, role: role),
      saveLabel: isEditing ? 'Save Changes' : 'Create Role',
      onSave: (panelContext) async {
        return await formKey.currentState?.submit() ?? false;
      },
    );
  }

  @override
  ConsumerState<AdminRoleFormScreen> createState() =>
      AdminRoleFormScreenState();
}

class AdminRoleFormScreenState extends ConsumerState<AdminRoleFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  AdminRoleController get controller =>
      ref.read(adminRoleControllerProvider.notifier);

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final PermissionSelectionController _permissions;

  bool get _isEditing => widget.role != null;

  @override
  void initState() {
    super.initState();
    final role = widget.role;
    _nameController = TextEditingController(text: role?.name ?? '');
    _descriptionController = TextEditingController(
      text: role?.description ?? '',
    );
    _permissions = PermissionSelectionController(role?.permissions ?? const []);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _permissions.dispose();
    super.dispose();
  }

  /// Saves the role. Returns `true` on success, `false` to keep the panel open.
  Future<bool> submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return false;

    if (_permissions.permissions.isEmpty) {
      AppSnackbar.error('Select at least one permission for this role');
      return false;
    }

    await controller.save(
      AdminRoleRequest(
        id: widget.role?.id,
        name: _nameController.text,
        description: _descriptionController.text,
        permissions: _permissions.permissions,
      ),
    );

    if (!mounted) return false;

    final saved = ref
        .read(adminRoleControllerProvider)
        .handleResult(
          successMessage: _isEditing
              ? 'Role updated successfully'
              : 'Role created successfully',
          fallbackErrorMessage: _isEditing
              ? 'Failed to update role'
              : 'Failed to create role',
        );

    // The signed-in admin may hold this role's permissions only through the
    // super admin, who never has one, so the session needs no reload here.
    return saved;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppFieldLabel(text: 'Role Name', isRequired: true),
          AppSpacing.xs.h,
          AppTextField(
            controller: _nameController,
            validator: (value) =>
                Validators.required(context, value, fieldName: 'Role name'),
            decoration: const InputDecoration(
              hintText: 'e.g. Support Agent, Finance Reviewer',
            ),
          ),
          AppSpacing.lg.h,
          const AppFieldLabel(text: 'Description', isRequired: false),
          AppSpacing.xs.h,
          AppTextField(
            controller: _descriptionController,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'What this role is for',
            ),
          ),
          AppSpacing.xl.h,
          Divider(height: 1, color: colors.borderLight.withValues(alpha: 0.6)),
          AppSpacing.xl.h,
          const AppFieldLabel(text: 'Permissions', isRequired: true),
          AppSpacing.xs.h,
          Text(
            'View is needed to open a page, so choosing Edit, Create or Delete also chooses View.',
            style: context.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceSecondary,
            ),
          ),
          AppSpacing.md.h,
          PermissionMatrix(controller: _permissions),
          AppSpacing.xl.h,
        ],
      ),
    );
  }
}
