import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/shared/controllers/selection.controller.dart';
import '../../data/models/permission.model.dart';

/// The permissions ticked in the role form.
///
/// Keeps every resource consistent: anything other than View needs View (the
/// admin could not open the page otherwise), so ticking Edit also ticks View,
/// and unticking View clears the whole resource.
class PermissionSelectionController extends SelectionController<Permission> {
  PermissionSelectionController(super.initial);

  Set<Permission> get permissions => value.toSet();

  bool hasAny(PermissionResource resource) =>
      value.any((permission) => permission.resource == resource);

  bool hasAll(PermissionResource resource) => resource.actions.every(
    (action) => isSelected(Permission(resource: resource, action: action)),
  );

  @override
  void toggle(Permission value) {
    final permission = value;
    if (isSelected(permission)) {
      this.value = [
        for (final item in this.value)
          if (item != permission &&
              !(permission.action.isRead &&
                  item.resource == permission.resource))
            item,
      ];
      return;
    }

    final view = Permission(
      resource: permission.resource,
      action: PermissionAction.read,
    );
    this.value = [
      ...this.value,
      if (!permission.action.isRead && !isSelected(view)) view,
      permission,
    ];
  }

  /// Ticks every action of [resource], or clears it.
  void setResource(PermissionResource resource, {required bool selected}) {
    final others = [
      for (final item in value)
        if (item.resource != resource) item,
    ];
    value = [
      ...others,
      if (selected)
        for (final action in resource.actions)
          Permission(resource: resource, action: action),
    ];
  }

  void setAll({required bool selected}) {
    value = [
      if (selected)
        for (final resource in PermissionResource.values)
          for (final action in resource.actions)
            Permission(resource: resource, action: action),
    ];
  }
}
