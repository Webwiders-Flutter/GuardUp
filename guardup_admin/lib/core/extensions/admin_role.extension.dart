import '/features/admin_access/data/models/admin_role.model.dart';

/// Display helpers for [AdminRole].
extension AdminRoleX on AdminRole {
  /// The trimmed description, or `null` when it is missing or blank.
  String? get descriptionText {
    final text = description?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  /// How many modules the role gives any access to.
  int get moduleCount =>
      permissions.map((permission) => permission.resource).toSet().length;

  /// e.g. `5 modules · 11 permissions`.
  String get accessSummary {
    final modules = moduleCount;
    final total = permissions.length;
    final moduleText = modules == 1 ? '1 module' : '$modules modules';
    final permissionText = total == 1 ? '1 permission' : '$total permissions';
    return total == 0 ? 'No access' : '$moduleText · $permissionText';
  }
}
