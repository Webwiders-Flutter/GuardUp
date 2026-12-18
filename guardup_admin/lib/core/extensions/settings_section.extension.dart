import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/permission.extension.dart';
import '/features/settings/presentation/models/settings_section.enum.dart';

/// Which permission each settings tab follows.
///
/// A tab about money follows Transactions, booking rules follow Bookings, and
/// so on: an admin who can only view bookings sees the booking settings
/// read-only. Everything on the page also needs the Settings permission.
extension SettingsSectionPermissionX on SettingsSection {
  /// The resource this tab belongs to, or `null` when only the Settings
  /// permission applies.
  PermissionResource? get resource {
    switch (this) {
      case SettingsSection.fees:
      case SettingsSection.withdrawals:
        return PermissionResource.transactions;
      case SettingsSection.bookings:
        return PermissionResource.bookings;
      case SettingsSection.documents:
        return PermissionResource.documentTypes;
      case SettingsSection.support:
        return PermissionResource.support;
      case SettingsSection.overview:
      case SettingsSection.maintenance:
      case SettingsSection.mobileApps:
      case SettingsSection.assistant:
        return null;
    }
  }
}

extension SettingsSectionRefX on WidgetRef {
  /// Whether the tab is shown. Ask GuardUp stays with the super admin.
  bool canViewSection(SettingsSection section) {
    if (section == SettingsSection.assistant) return isSuperAdmin;
    final resource = section.resource;
    return resource == null || can(resource, PermissionAction.read);
  }

  /// Whether the tab's fields can be edited.
  bool canEditSection(SettingsSection section) {
    if (!can(PermissionResource.settings, PermissionAction.update)) {
      return false;
    }
    if (section == SettingsSection.assistant) return isSuperAdmin;
    final resource = section.resource;
    return resource == null || can(resource, PermissionAction.update);
  }
}
