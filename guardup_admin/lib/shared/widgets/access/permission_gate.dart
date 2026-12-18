import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/permission.extension.dart';

/// Shows [child] only when the signed-in admin may do [action] on [resource].
/// Shows [fallback] (nothing by default) otherwise.
///
/// Hiding a control is a convenience: the database rejects the call anyway, so
/// never rely on this widget for protection.
class PermissionGate extends ConsumerWidget {
  const PermissionGate({
    super.key,
    required this.resource,
    required this.action,
    required this.child,
    this.fallback = const SizedBox.shrink(),
  });

  final PermissionResource resource;
  final PermissionAction action;
  final Widget child;
  final Widget fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.can(resource, action) ? child : fallback;
}
