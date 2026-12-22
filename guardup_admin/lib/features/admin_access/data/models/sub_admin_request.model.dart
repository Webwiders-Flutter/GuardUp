import '/core/constants/api/json_keys.dart';

/// Payload of the `create` action of the manage-subadmin Edge Function.
class SubAdminCreateRequest {
  const SubAdminCreateRequest({
    required this.name,
    required this.email,
    required this.password,
    required this.adminRoleId,
  });

  final String name;
  final String email;
  final String password;
  final String adminRoleId;

  Map<String, dynamic> toJson() => <String, dynamic>{
    JsonKeys.name: name.trim(),
    JsonKeys.email: email.trim(),
    JsonKeys.password: password,
    JsonKeys.adminRoleId: adminRoleId,
  };
}

/// Payload of the `update` action. Null fields stay unchanged; a blank
/// [password] is not sent.
class SubAdminUpdateRequest {
  const SubAdminUpdateRequest({
    required this.userId,
    this.name,
    this.email,
    this.adminRoleId,
    this.password,
  });

  final String userId;
  final String? name;
  final String? email;
  final String? adminRoleId;
  final String? password;

  Map<String, dynamic> toJson() => <String, dynamic>{
    JsonKeys.userId: userId,
    if (name != null) JsonKeys.name: name!.trim(),
    if (email != null) JsonKeys.email: email!.trim(),
    if (adminRoleId != null) JsonKeys.adminRoleId: adminRoleId,
    if (password != null && password!.isNotEmpty) JsonKeys.password: password,
  };
}
