import 'package:freezed_annotation/freezed_annotation.dart';

import 'permission.model.dart';

export 'admin_role_request.model.dart';
export 'permission.model.dart';

part 'admin_role.model.freezed.dart';
part 'admin_role.model.g.dart';

/// The id and name of an admin role, as embedded in a sub-admin row and the
/// sign-in session.
@freezed
abstract class AdminRoleSummary with _$AdminRoleSummary {
  const factory AdminRoleSummary({required String id, required String name}) =
      _AdminRoleSummary;

  factory AdminRoleSummary.fromJson(Map<String, dynamic> json) =>
      _$AdminRoleSummaryFromJson(json);
}

/// A role the super admin creates and assigns to sub-admins, backed by
/// `public.admin_roles` with its `public.permissions` rows embedded.
@freezed
abstract class AdminRole with _$AdminRole {
  const factory AdminRole({
    required String id,
    required String name,
    String? description,
    @JsonKey(fromJson: Permission.parseList, includeToJson: false)
    @Default(<Permission>[])
    List<Permission> permissions,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _AdminRole;

  factory AdminRole.fromJson(Map<String, dynamic> json) =>
      _$AdminRoleFromJson(json);
}
