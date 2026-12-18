import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

/// What a permission allows on a resource (`public.permission_action`).
enum PermissionAction {
  @JsonValue('READ')
  read('READ'),

  @JsonValue('CREATE')
  create('CREATE'),

  @JsonValue('UPDATE')
  update('UPDATE'),

  @JsonValue('DELETE')
  delete('DELETE');

  const PermissionAction(this.apiValue);

  /// Value stored in the database.
  final String apiValue;

  bool get isRead => this == PermissionAction.read;

  String get label {
    switch (this) {
      case PermissionAction.read:
        return 'View';
      case PermissionAction.create:
        return 'Create';
      case PermissionAction.update:
        return 'Edit';
      case PermissionAction.delete:
        return 'Delete';
    }
  }

  IconData get icon {
    switch (this) {
      case PermissionAction.read:
        return Icons.visibility_outlined;
      case PermissionAction.create:
        return Icons.add_circle_outline_rounded;
      case PermissionAction.update:
        return Icons.edit_outlined;
      case PermissionAction.delete:
        return Icons.delete_outline_rounded;
    }
  }
}
