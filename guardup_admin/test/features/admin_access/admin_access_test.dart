import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/app/routes/admin_navigation.dart';
import 'package:guardup_admin/core/constants/api/json_keys.dart';
import 'package:guardup_admin/core/enums/permission_action.enum.dart';
import 'package:guardup_admin/core/enums/permission_resource.enum.dart';
import 'package:guardup_admin/core/extensions/settings_section.extension.dart';
import 'package:guardup_admin/features/settings/presentation/models/settings_section.enum.dart';
import 'package:guardup_admin/features/admin_access/data/models/admin_role_request.model.dart';
import 'package:guardup_admin/features/admin_access/data/models/admin_session.model.dart';
import 'package:guardup_admin/features/admin_access/data/models/permission.model.dart';
import 'package:guardup_admin/features/admin_access/presentation/controllers/permission_selection.controller.dart';

Permission perm(PermissionResource r, PermissionAction a) =>
    Permission(resource: r, action: a);

void main() {
  group('Permission.parseList', () {
    test('drops unknown resources and actions', () {
      final list = Permission.parseList([
        {'resource': 'USERS', 'action': 'READ'},
        {'resource': 'FUTURE_THING', 'action': 'READ'},
        {'resource': 'USERS', 'action': 'EXPLODE'},
        'garbage',
      ]);
      expect(list, [perm(PermissionResource.users, PermissionAction.read)]);
    });

    test(
      'non-list is empty',
      () => expect(Permission.parseList(null), isEmpty),
    );
  });

  group('AdminSession.can', () {
    test('super admin can do everything', () {
      const session = AdminSession(isSuperAdmin: true);
      expect(
        session.can(PermissionResource.settings, PermissionAction.delete),
        isTrue,
      );
    });

    test('sub-admin only gets what was granted', () {
      final session = AdminSession(
        permissions: [perm(PermissionResource.users, PermissionAction.read)],
      );
      expect(session.canView(PermissionResource.users), isTrue);
      expect(
        session.can(PermissionResource.users, PermissionAction.update),
        isFalse,
      );
      expect(session.canView(PermissionResource.bookings), isFalse);
    });
  });

  group('AdminRoleRequest.toParams', () {
    test('trims and sorts permissions', () {
      final params = AdminRoleRequest(
        name: '  Support  ',
        permissions: {
          perm(PermissionResource.users, PermissionAction.update),
          perm(PermissionResource.dashboard, PermissionAction.read),
        },
      ).toParams();
      expect(params[JsonKeys.pName], 'Support');
      final list = params[JsonKeys.pPermissions] as List;
      expect(list.first[JsonKeys.resource], 'DASHBOARD');
      expect(list.last[JsonKeys.action], 'UPDATE');
    });
  });

  group('PermissionSelectionController', () {
    test('ticking edit also ticks view; unticking view clears resource', () {
      final c = PermissionSelectionController(const []);
      c.toggle(perm(PermissionResource.users, PermissionAction.update));
      expect(c.permissions, {
        perm(PermissionResource.users, PermissionAction.read),
        perm(PermissionResource.users, PermissionAction.update),
      });
      c.toggle(perm(PermissionResource.users, PermissionAction.read));
      expect(c.permissions, isEmpty);
    });

    test('setResource and setAll', () {
      final c = PermissionSelectionController(const []);
      c.setResource(PermissionResource.services, selected: true);
      expect(c.hasAll(PermissionResource.services), isTrue);
      c.setResource(PermissionResource.services, selected: false);
      expect(c.hasAny(PermissionResource.services), isFalse);
      c.setAll(selected: true);
      expect(c.hasAll(PermissionResource.users), isTrue);
    });
  });

  group('AdminNavigation', () {
    final session = AdminSession(
      permissions: [perm(PermissionResource.users, PermissionAction.read)],
    );

    test('guards routes by resource', () {
      expect(AdminNavigation.isAllowed(session, '/users'), isTrue);
      expect(AdminNavigation.isAllowed(session, '/users/abc'), isTrue);
      expect(AdminNavigation.isAllowed(session, '/bookings'), isFalse);
    });

    test('role and sub-admin pages are super admin only', () {
      expect(AdminNavigation.isAllowed(session, '/sub-admins'), isFalse);
      expect(AdminNavigation.isAllowed(session, '/admin-roles'), isFalse);
      expect(
        AdminNavigation.isAllowed(
          const AdminSession(isSuperAdmin: true),
          '/sub-admins',
        ),
        isTrue,
      );
    });

    test('sidebar hides what is not allowed', () {
      final routes = AdminNavigation.visibleSections(
        AdminNavigation.sections,
        session,
      ).expand((s) => s.items).map((i) => i.route).toList();
      expect(routes, isNot(contains('/bookings')));
    });

    test('homeFor never returns a forbidden route', () {
      expect(
        AdminNavigation.isAllowed(session, AdminNavigation.homeFor(session)),
        isTrue,
      );
    });
  });

  group('SettingsSection permissions', () {
    test('each tab follows the area it belongs to', () {
      expect(SettingsSection.bookings.resource, PermissionResource.bookings);
      expect(SettingsSection.fees.resource, PermissionResource.transactions);
      expect(
        SettingsSection.withdrawals.resource,
        PermissionResource.transactions,
      );
      expect(SettingsSection.maintenance.resource, isNull);
    });

    test('every tab resource offers the update action', () {
      for (final section in SettingsSection.values) {
        final resource = section.resource;
        if (resource == null) continue;
        expect(resource.actions, contains(PermissionAction.update));
      }
    });
  });
}
