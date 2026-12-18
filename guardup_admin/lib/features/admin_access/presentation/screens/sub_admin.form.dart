import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/admin_role.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/core/utils/validators.dart';
import '/shared/controllers/selection.controller.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_input_label.dart';
import '/shared/widgets/inputs/app_radio.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '../../data/models/admin_role.model.dart';
import '../../data/models/sub_admin.model.dart';
import '../../di/admin_access.providers.dart';
import '../controllers/sub_admin.controller.dart';

/// Create / edit form of a sub-admin, opened in a side panel.
class SubAdminFormScreen extends ConsumerStatefulWidget {
  const SubAdminFormScreen({super.key, this.subAdmin});

  final SubAdmin? subAdmin;

  static Future<bool?> showAsSidebar({
    required BuildContext context,
    SubAdmin? subAdmin,
  }) {
    final formKey = GlobalKey<SubAdminFormScreenState>();
    final isEditing = subAdmin != null;

    return AppSidePanel.show<bool>(
      context: context,
      title: isEditing ? 'Edit Sub Admin' : 'Add Sub Admin',
      subtitle: isEditing
          ? 'Change the name, the role or the password of this sub-admin'
          : 'Create a sign-in for a sub-admin and choose their role',
      body: SubAdminFormScreen(key: formKey, subAdmin: subAdmin),
      saveLabel: isEditing ? 'Save Changes' : 'Create Sub Admin',
      onSave: (panelContext) async {
        return await formKey.currentState?.submit() ?? false;
      },
    );
  }

  @override
  ConsumerState<SubAdminFormScreen> createState() => SubAdminFormScreenState();
}

class SubAdminFormScreenState extends ConsumerState<SubAdminFormScreen> {
  static const int _minPasswordLength = 8;

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  SubAdminController get controller =>
      ref.read(subAdminControllerProvider.notifier);

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  late final SelectionController<String> _roleController;

  bool get _isEditing => widget.subAdmin != null;

  @override
  void initState() {
    super.initState();
    final subAdmin = widget.subAdmin;
    _nameController = TextEditingController(text: subAdmin?.name ?? '');
    _emailController = TextEditingController(text: subAdmin?.email ?? '');
    _passwordController = TextEditingController();
    _roleController = SelectionController<String>([
      ?subAdmin?.adminRoleId,
    ], isSingleSelection: true);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _roleController.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    // Editing: blank keeps the current password.
    if (_isEditing && (value == null || value.isEmpty)) return null;
    return Validators.password(context, value, minLength: _minPasswordLength);
  }

  /// Saves the sub-admin. Returns `true` on success, `false` to keep the panel
  /// open.
  Future<bool> submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return false;

    final roleId = _roleController.value.firstOrNull;
    if (roleId == null) {
      AppSnackbar.error('Choose a role for this sub-admin');
      return false;
    }

    final subAdmin = widget.subAdmin;
    if (subAdmin == null) {
      await controller.createRecord(
        SubAdminCreateRequest(
          name: _nameController.text,
          email: _emailController.text,
          password: _passwordController.text,
          adminRoleId: roleId,
        ),
      );
    } else {
      await controller.updateRecord(
        SubAdminUpdateRequest(
          userId: subAdmin.id,
          name: _nameController.text,
          adminRoleId: roleId,
          password: _passwordController.text,
        ),
      );
    }

    if (!mounted) return false;

    final saved = ref
        .read(subAdminControllerProvider)
        .handleResult(
          successMessage: _isEditing
              ? 'Sub-admin updated successfully'
              : 'Sub-admin created successfully',
          fallbackErrorMessage: _isEditing
              ? 'Failed to update sub-admin'
              : 'Failed to create sub-admin',
        );
    if (saved && !controller.lastEmailSent) _warnEmailNotSent();
    return saved;
  }

  void _warnEmailNotSent() => AppSnackbar.warning(
    'Saved, but the email could not be sent. Share the details with them directly.',
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final roles = ref.watch(adminRoleControllerProvider);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppFieldLabel(text: 'Full Name', isRequired: true),
          AppSpacing.xs.h,
          AppTextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            validator: (value) =>
                Validators.required(context, value, fieldName: 'Name'),
            decoration: const InputDecoration(hintText: 'e.g. Priya Sharma'),
          ),
          AppSpacing.lg.h,
          const AppFieldLabel(text: 'Email', isRequired: true),
          AppSpacing.xs.h,
          AppTextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            // The email is the login and cannot change after creation.
            readOnly: _isEditing,
            enabled: !_isEditing,
            validator: (value) => Validators.email(context, value),
            decoration: const InputDecoration(hintText: 'name@company.com'),
          ),
          AppSpacing.lg.h,
          AppFieldLabel(
            text: _isEditing ? 'New Password' : 'Password',
            isRequired: !_isEditing,
            isOptional: _isEditing,
          ),
          AppSpacing.xs.h,
          AppTextField.password(
            controller: _passwordController,
            validator: _validatePassword,
            decoration: InputDecoration(
              hintText: _isEditing
                  ? 'Leave blank to keep the current password'
                  : 'At least $_minPasswordLength characters',
            ),
          ),
          AppSpacing.xs.h,
          Text(
            _isEditing ? 'Share a new password with the sub-admin yourself.' : 'Share this password with the sub-admin yourself. They can change it from My Account.',
            style: context.textTheme.bodySmall?.colour(
              colors.onSurfaceSecondary,
            ),
          ),
          AppSpacing.xl.h,
          Divider(height: 1, color: colors.borderLight.withValues(alpha: 0.6)),
          AppSpacing.xl.h,
          const AppFieldLabel(text: 'Role', isRequired: true),
          AppSpacing.xs.h,
          roles.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Text(
              'Could not load roles',
              style: context.textTheme.bodyMedium?.colour(colors.error),
            ),
            data: (items) => items.isEmpty
                ? Text(
                    'There are no roles yet. Create a role first, then come back to add the sub-admin.',
                    style: context.textTheme.bodyMedium?.colour(
                      colors.onSurfaceSecondary,
                    ),
                  )
                : AppRadio<String>(
                    controller: _roleController,
                    type: AppRadioType.radio,
                    isRow: false,
                    spacing: AppSpacing.md,
                    optionsList: [
                      for (final AdminRole role in items)
                        AppRadioOption(
                          value: role.id,
                          label: role.name,
                          subtitle: role.accessSummary,
                        ),
                    ],
                  ),
          ),
          AppSpacing.xl.h,
        ],
      ),
    );
  }
}
