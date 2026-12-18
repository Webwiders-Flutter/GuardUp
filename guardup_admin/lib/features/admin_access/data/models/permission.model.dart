import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/constants/api/json_keys.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';

part 'permission.model.freezed.dart';
part 'permission.model.g.dart';

/// One grant: [action] on [resource] (`public.permissions`, without the target).
///
/// Unknown values (a newer database than this build) are dropped by
/// [Permission.tryParse], never turned into a default that would grant access.
@freezed
abstract class Permission with _$Permission {
  const Permission._();

  const factory Permission({
    required PermissionResource resource,
    required PermissionAction action,
  }) = _Permission;

  factory Permission.fromJson(Map<String, dynamic> json) =>
      _$PermissionFromJson(json);

  /// The permission in [json], or `null` when its resource or action is not
  /// known to this build.
  static Permission? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final resource = _byApiValue(
      PermissionResource.values,
      json[JsonKeys.resource],
      (value) => value.apiValue,
    );
    final action = _byApiValue(
      PermissionAction.values,
      json[JsonKeys.action],
      (value) => value.apiValue,
    );
    if (resource == null || action == null) return null;
    return Permission(resource: resource, action: action);
  }

  /// Parses a JSON list, skipping entries this build does not know.
  static List<Permission> parseList(Object? json) {
    if (json is! List) return const [];
    return [for (final entry in json) ?tryParse(entry)];
  }

  static T? _byApiValue<T>(
    List<T> values,
    Object? raw,
    String Function(T value) apiValue,
  ) {
    if (raw is! String) return null;
    for (final value in values) {
      if (apiValue(value) == raw) return value;
    }
    return null;
  }
}
