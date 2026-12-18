import 'package:freezed_annotation/freezed_annotation.dart';

import '/features/users/data/enums/user_role.enum.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import 'admin_role.model.dart';

part 'admin_session.model.freezed.dart';
part 'admin_session.model.g.dart';

/// What the admin panel knows about the signed-in admin, from
/// `get_my_admin_session()`. Drives the sidebar, route guards and buttons;
/// the database enforces the same rules.
@freezed
abstract class AdminSession with _$AdminSession {
  const AdminSession._();

  const factory AdminSession({
    /// `true` for the super admin, who can do everything.
    @Default(false) bool isSuperAdmin,

    /// Only [UserRoleType.admin] and [UserRoleType.subadmin] reach the panel;
    /// anything unknown is a sub-admin without a role, so it can do nothing.
    @Default(UserRoleType.subadmin)
    @JsonKey(unknownEnumValue: UserRoleType.subadmin)
    UserRoleType role,
    AdminRoleSummary? adminRole,
    @JsonKey(fromJson: Permission.parseList)
    @Default(<Permission>[])
    List<Permission> permissions,
  }) = _AdminSession;

  factory AdminSession.fromJson(Map<String, dynamic> json) =>
      _$AdminSessionFromJson(json);

  /// Whether the admin may do [action] on [resource].
  bool can(PermissionResource resource, PermissionAction action) {
    if (isSuperAdmin) return true;
    return permissions.any(
      (permission) =>
          permission.resource == resource && permission.action == action,
    );
  }

  /// Whether the admin may open the page of [resource].
  bool canView(PermissionResource resource) =>
      can(resource, PermissionAction.read);
}
