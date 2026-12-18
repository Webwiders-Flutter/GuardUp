import 'package:freezed_annotation/freezed_annotation.dart';

import '/features/users/data/enums/user_status.enum.dart';
import 'admin_role.model.dart';

export 'sub_admin_request.model.dart';

part 'sub_admin.model.freezed.dart';
part 'sub_admin.model.g.dart';

/// A sub-admin account: a `public.users` row with role SUBADMIN and its
/// `admin_roles` embed.
@freezed
abstract class SubAdmin with _$SubAdmin {
  const factory SubAdmin({
    required String id,
    required String name,
    required String email,
    String? phoneNumber,
    @Default('+91') String phoneCode,
    @Default(UserStatus.incomplete)
    @JsonKey(unknownEnumValue: UserStatus.incomplete)
    UserStatus status,
    String? adminRoleId,
    @JsonKey(name: 'admin_roles') AdminRoleSummary? adminRole,
    DateTime? createdAt,
  }) = _SubAdmin;

  factory SubAdmin.fromJson(Map<String, dynamic> json) =>
      _$SubAdminFromJson(json);
}
