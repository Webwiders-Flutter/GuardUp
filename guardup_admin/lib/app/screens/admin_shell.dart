import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_constants.dart';
import '/app/routes/admin_navigation.dart';
import '/core/constants/app_spacing.dart';
import '/core/constants/app_strings.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/core/error/api_exception.dart';
import '/features/admin_access/data/models/admin_session.model.dart';
import '/features/admin_access/di/admin_access.providers.dart';
import '/features/ask_guardup/ask_guardup.dart';
import '/shared/widgets/state/app_state_view.dart';
import 'no_access_screen.dart';
import '/shared/widgets/admin_layout/admin_command_palette.dart';
import '/shared/widgets/admin_layout/admin_scaffold.dart';
import 'widgets/shell_account_menu.dart';
import 'widgets/shell_notification_button.dart';
import 'widgets/shell_theme_menu.dart';

/// Authenticated shell around every admin page.
///
/// Binds [AdminScaffold] to go_router: the current location drives the
/// sidebar highlight, breadcrumbs and page title (all derived from
/// [AdminNavigation]), and the routed page is rendered as the body.
///
/// The sidebar and command palette list only what the signed-in admin may open
/// (see [AdminNavigation.visibleSections]). While the admin's permissions load,
/// or when the account may not use the panel, the shell shows that instead.
class AdminShell extends ConsumerWidget {
  const AdminShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(adminSessionControllerProvider);

    final data = session.value;
    if (data != null) {
      return _AdminShellContent(
        navigationShell: navigationShell,
        session: data,
      );
    }

    final error = session.error;
    if (error != null) {
      return NoAccessScreen(
        failedToLoad:
            !(error is ApiException && error.type == ApiErrorType.forbidden),
      );
    }

    return const Scaffold(body: AppStateView.loading());
  }
}

class _AdminShellContent extends StatelessWidget {
  const _AdminShellContent({
    required this.navigationShell,
    required this.session,
  });

  final StatefulNavigationShell navigationShell;
  final AdminSession session;

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;

    void navigate(String route) {
      if (route != location) context.go(route);
    }

    return AdminScaffold(
      sections: AdminNavigation.visibleSections(
        AdminNavigation.sections,
        session,
      ),
      footerItems: [
        for (final item in AdminNavigation.footerItems)
          if (item.route == null ||
              AdminNavigation.isAllowed(session, item.route!))
            item,
      ],
      location: location,
      page: AdminNavigation.pageFor(location),
      onNavigate: navigate,
      onSearch: () => AdminCommandPalette.show(
        context,
        sections: AdminNavigation.visibleSections(
          AdminNavigation.searchable,
          session,
        ),
        onSelect: (item) {
          if (item.route != null) navigate(item.route!);
        },
      ),
      topBarActions: const [
        // Not released yet: debug builds only.
        if (AppConstants.showAskGuardUp) AskGuardUpButton(),
        ShellNotificationButton(),
        ShellThemeMenu(),
        _ActionDivider(),
        ShellAccountMenu(),
      ],
      sidebarFooter: const _VersionLabel(),
      body: navigationShell,
    );
  }
}

class _ActionDivider extends StatelessWidget {
  const _ActionDivider();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSpacing.xxl,
      child: VerticalDivider(width: 1, color: context.colors.borderLight),
    );
  }
}

class _VersionLabel extends StatelessWidget {
  const _VersionLabel();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.md,
        top: AppSpacing.xs,
        bottom: AppSpacing.xs,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          '${AppStrings.appName} · v${AppStrings.appVersion}',
          style: context.textTheme.labelSmall?.colour(
            context.colors.onSurfaceSecondary.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }
}
