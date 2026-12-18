import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/features/admin_access/di/admin_access.providers.dart';

/// Permission checks for the signed-in admin.
///
/// These only decide what the panel shows. The database enforces the same
/// rules (see documentation/admin_roles_and_permissions.md), so a hidden button
/// is a convenience and never the protection.
extension PermissionRefX on WidgetRef {
  /// Whether the admin may do [action] on [resource]. `false` until the
  /// session is loaded.
  bool can(PermissionResource resource, PermissionAction action) =>
      watch(adminSessionControllerProvider).value?.can(resource, action) ??
      false;

  /// Whether the admin is the super admin (manages roles and sub-admins).
  bool get isSuperAdmin =>
      watch(adminSessionControllerProvider).value?.isSuperAdmin ?? false;
}
