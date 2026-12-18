import '/core/constants/api/json_keys.dart';
import 'permission.model.dart';

/// Payload of `save_admin_role` (create when [id] is null, otherwise update).
class AdminRoleRequest {
  const AdminRoleRequest({
    required this.name,
    required this.permissions,
    this.id,
    this.description,
  });

  final String? id;
  final String name;
  final String? description;
  final Set<Permission> permissions;

  /// RPC parameters. Permissions are sorted so the same selection always
  /// produces the same payload.
  Map<String, dynamic> toParams() {
    final sorted = permissions.toList()
      ..sort((a, b) {
        final byResource = a.resource.index.compareTo(b.resource.index);
        return byResource != 0
            ? byResource
            : a.action.index.compareTo(b.action.index);
      });

    return <String, dynamic>{
      JsonKeys.pRoleId: id,
      JsonKeys.pName: name.trim(),
      JsonKeys.pDescription: description?.trim(),
      JsonKeys.pPermissions: [
        for (final permission in sorted)
          {
            JsonKeys.resource: permission.resource.apiValue,
            JsonKeys.action: permission.action.apiValue,
          },
      ],
    };
  }
}
