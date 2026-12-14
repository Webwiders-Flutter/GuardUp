import 'package:flutter/material.dart';

import '/core/constants/app_constants.dart';
import '/features/ask_guardup/ask_guardup.dart';
import '/features/auth/presentation/screens/profile.screen.dart';
import '/features/bookings/presentation/screens/bookings_management.screen.dart';
import '/features/transactions/presentation/screens/transactions_management.screen.dart';
import '/features/company_bodyguards/presentation/screens/company_bodyguards_management.screen.dart';
import '/features/dashboard/presentation/screens/dashboard.screen.dart';
import '/features/document-type/presentation/screens/document_type_management.screen.dart';
import '/features/help-support/presentation/screens/help_support_management.screen.dart';
import '/features/legal/data/enums/content_type.enum.dart';
import '/features/legal/presentation/screens/content_management.screen.dart';
import '/features/membership/presentation/screens/membership_plan_management.screen.dart';
import '/features/notifications/presentation/screens/notification_management.screen.dart';
import '/features/promotions/presentation/screens/promotions_management.screen.dart';
import '/features/reports/presentation/screens/user_reports_management.screen.dart';
import '/features/services/presentation/screens/services_management.screen.dart';
import '/features/settings/presentation/screens/admin_settings.screen.dart';
import '/features/users/data/enums/user_role.enum.dart';
import '/features/users/presentation/screens/users_management.screen.dart';
import '/shared/widgets/admin_layout/models.dart';

/// The admin console's navigation tree: sidebar sections, pinned footer items
/// and the fallback page shown when a location matches nothing.
///
/// Adding a page = adding an [AdminNavItem] here. The sidebar, breadcrumbs,
/// page title and command palette all derive from this single definition.
final class AdminNavigation {
  AdminNavigation._();

  static const AdminNavItem dashboard = AdminNavItem(
    icon: Icons.space_dashboard_outlined,
    label: 'Dashboard',
    route: DashboardScreen.route,
    description: 'Platform overview, key metrics and recent activity',
    matchPrefix: false,
  );

  static const AdminNavItem bookings = AdminNavItem(
    icon: Icons.calendar_month_outlined,
    label: 'Bookings',
    route: BookingsManagementScreen.route,
    description: 'Client bodyguard bookings, assignments and dispatch audit',
  );

  static const AdminNavItem ads = AdminNavItem(
    icon: Icons.campaign_outlined,
    label: 'Advertisements',
    route: PromotionsManagementScreen.route,
    description: 'Company banner advertisements: schedule, fee and suspension',
  );

  static const AdminNavItem reports = AdminNavItem(
    icon: Icons.flag_outlined,
    label: 'Reports',
    route: UserReportsManagementScreen.route,
    description: 'User reports against booking parties and their review',
  );

  static const AdminNavItem transactions = AdminNavItem(
    icon: Icons.receipt_long_outlined,
    label: 'Transactions',
    route: TransactionsManagementScreen.route,
    description: 'Booking payments, refunds, earnings, commissions and fees',
  );

  static final List<AdminNavSection> sections = [
    (title: null, items: const [dashboard]),
    (title: 'Operations', items: const [bookings, transactions, reports, ads]),
    (
      title: 'Users',
      items: [
        AdminNavItem(
          icon: Icons.person_outline_rounded,
          label: 'Customers',
          route: UsersManagementScreen.roleLocation(UserRoleType.customer),
          description: 'Manage GuardUp client accounts',
        ),
        AdminNavItem(
          icon: Icons.security_outlined,
          label: 'Bodyguards',
          route: UsersManagementScreen.roleLocation(UserRoleType.guard),
          description: 'Bodyguard personnel and credentials',
          children: [
            AdminNavItem(
              icon: Icons.people_outline_rounded,
              label: 'All Bodyguards',
              route: UsersManagementScreen.roleLocation(UserRoleType.guard),
              description: 'All bodyguards filtered by verification status',
              matchPrefix: false,
            ),
            AdminNavItem(
              icon: Icons.assignment_late_outlined,
              label: 'Expired Requests',
              route: UsersManagementScreen.expiredRequestsLocation(
                UserRoleType.guard,
              ),
              description:
                  'Active bodyguards with resubmitted or expired documents',
            ),
          ],
        ),
        AdminNavItem(
          icon: Icons.business_outlined,
          label: 'Companies',
          route: UsersManagementScreen.roleLocation(UserRoleType.company),
          description: 'Security firms and partner accounts',
          children: [
            AdminNavItem(
              icon: Icons.apartment_outlined,
              label: 'All Companies',
              route: UsersManagementScreen.roleLocation(UserRoleType.company),
              description: 'All companies filtered by verification status',
              matchPrefix: false,
            ),
            AdminNavItem(
              icon: Icons.assignment_late_outlined,
              label: 'Expired Requests',
              route: UsersManagementScreen.expiredRequestsLocation(
                UserRoleType.company,
              ),
              description:
                  'Active companies with resubmitted or expired documents',
            ),
          ],
        ),
        AdminNavItem(
          icon: Icons.groups_outlined,
          label: 'Company Bodyguards',
          route: CompanyBodyguardsManagementScreen.route,
          description: 'Bodyguards added by security companies',
          children: [
            AdminNavItem(
              icon: Icons.groups_outlined,
              label: 'All Bodyguards',
              route: CompanyBodyguardsManagementScreen.route,
              description:
                  'All company bodyguards filtered by verification status',
              matchPrefix: false,
            ),
            AdminNavItem(
              icon: Icons.assignment_late_outlined,
              label: 'Expired Requests',
              route: CompanyBodyguardsManagementScreen.expiredRequestsLocation,
              description: 'Active company bodyguards with resubmitted or expired documents',
            ),
          ],
        ),
      ],
    ),
    (
      title: 'Platform',
      items: const [
        AdminNavItem(
          icon: Icons.shield_outlined,
          label: 'Services',
          route: ServicesManagementScreen.route,
          description: 'Protection services catalog, ordering and status',
        ),
        AdminNavItem(
          icon: Icons.description_outlined,
          label: 'Document Types',
          route: DocumentTypeManagementScreen.route,
          description: 'Verification documents required per user role',
        ),
        AdminNavItem(
          icon: Icons.workspace_premium_outlined,
          label: 'Membership Plans',
          route: MembershipPlanManagementScreen.route,
          description: 'Customer membership tiers, pricing and discounts',
        ),
      ],
    ),
    (
      title: 'System',
      items: [
        AdminNavItem(
          icon: Icons.article_outlined,
          label: 'Policies & Content',
          route: ContentManagementScreen.route,
          description:
              'Terms & Conditions, Privacy Policy, About Us and other pages',
          children: [
            for (final type in ContentType.values)
              AdminNavItem(
                icon: type.icon,
                label: type.label,
                route: ContentManagementScreen.location(type),
                description: type.description,
              ),
          ],
        ),
        const AdminNavItem(
          icon: Icons.tune_rounded,
          label: 'Settings',
          route: AdminSettingsScreen.route,
          description: 'Platform preferences and configuration',
        ),
        const AdminNavItem(
          icon: Icons.support_agent_rounded,
          label: 'Help & Support',
          route: HelpSupportManagementScreen.route,
          description: 'Contact requests from the app and their resolution',
        ),
      ],
    ),
  ];

  static const List<AdminNavItem> footerItems = [
    AdminNavItem(
      icon: Icons.account_circle_outlined,
      label: 'My Account',
      route: ProfileScreen.route,
      description: 'Administrator profile and sign-in preferences',
    ),
  ];

  static const AdminNavItem notifications = AdminNavItem(
    icon: Icons.notifications_outlined,
    label: 'Notifications',
    route: NotificationManagementScreen.route,
    description: 'Platform push notifications and delivery logs',
  );

  /// Opened from the top bar, so it has no sidebar entry.
  static const AdminNavItem askGuardUp = AdminNavItem(
    icon: Icons.auto_awesome_outlined,
    label: 'Ask GuardUp',
    route: AskGuardUpScreen.route,
    description: 'AI assistant for admin questions',
  );

  /// Sections plus footer items, for lookups and the command palette.
  static List<AdminNavSection> get searchable => [
    ...sections,
    (title: 'Account', items: footerItems),
    (title: 'System', items: const [notifications]),
    // Not released yet: debug builds only.
    if (AppConstants.showAskGuardUp) (title: null, items: const [askGuardUp]),
  ];

  static const BreadcrumbItem _home = (
    label: 'Home',
    route: DashboardScreen.route,
    icon: Icons.home_rounded,
  );

  /// Page metadata for [location]: title, owning group and breadcrumbs
  /// (Home › Section › Group › Page). Falls back to the dashboard.
  static AdminPageMeta pageFor(String location) {
    final match = searchable.lookup(location);
    if (match == null || match.trail.last.route == DashboardScreen.route) {
      return (
        icon: dashboard.icon,
        title: dashboard.label,
        parentLabel: null,
        description: dashboard.description,
        breadcrumbs: [
          _home,
          (label: dashboard.label, route: dashboard.route, icon: null),
        ],
      );
    }

    final trail = match.trail;
    final page = trail.last;
    final sectionTitle = match.section.title;

    return (
      icon: page.icon,
      title: page.label,
      parentLabel: trail.length > 1 ? trail[trail.length - 2].label : null,
      description: page.description,
      breadcrumbs: [
        _home,
        if (sectionTitle != null)
          (label: sectionTitle, route: null, icon: null),
        for (final item in trail)
          (label: item.label, route: item.route, icon: item.icon),
      ],
    );
  }
}
