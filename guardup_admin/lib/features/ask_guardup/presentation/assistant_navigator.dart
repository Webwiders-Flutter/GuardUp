import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '/features/admin_access/presentation/screens/admin_roles_management.screen.dart';
import '/features/admin_access/presentation/screens/sub_admins_management.screen.dart';
import '/features/auth/presentation/screens/profile.screen.dart';
import '/features/bookings/data/enums/booking_status.enum.dart';
import '/features/bookings/presentation/screens/booking_details.screen.dart';
import '/features/bookings/presentation/screens/bookings_management.screen.dart';
import '/features/company_bodyguards/presentation/screens/company_bodyguards_management.screen.dart';
import '/features/company_bodyguards/presentation/widgets/company_bodyguard_review.panel.dart';
import '/features/dashboard/presentation/screens/dashboard.screen.dart';
import '/features/document-type/presentation/screens/document_type_management.screen.dart';
import '/features/help-support/presentation/screens/help_support_management.screen.dart';
import '/features/legal/data/enums/content_type.enum.dart';
import '/features/legal/presentation/screens/content_management.screen.dart';
import '/features/membership/presentation/screens/membership_plan_management.screen.dart';
import '/features/notifications/presentation/screens/notification_management.screen.dart';
import '/features/promotions/data/enums/promotion_status.enum.dart';
import '/features/promotions/presentation/screens/promotions_management.screen.dart';
import '/features/reports/data/enums/user_report_status.enum.dart';
import '/features/reports/presentation/screens/user_report_details.screen.dart';
import '/features/reports/presentation/screens/user_reports_management.screen.dart';
import '/features/services/presentation/screens/services_management.screen.dart';
import '/features/settings/presentation/models/settings_section.enum.dart';
import '/features/settings/presentation/screens/admin_settings.screen.dart';
import '/features/transactions/data/enums/transaction_reason.enum.dart';
import '/features/transactions/data/enums/transaction_status.enum.dart';
import '/features/transactions/presentation/screens/transactions_management.screen.dart';
import '/features/users/data/enums/user_role.enum.dart';
import '/features/users/data/enums/user_status.enum.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/features/users/presentation/screens/users_management.screen.dart';
import '/features/withdrawals/data/enums/withdrawal_status.enum.dart';
import '/features/withdrawals/presentation/screens/withdrawals_management.screen.dart';
import '../data/models/assistant_block.model.dart';

/// Turns an Ask GuardUp card destination into navigation. Single records open
/// in a side panel so the chat stays on screen.
final class AssistantNavigator {
  AssistantNavigator._();

  /// What tapping [destination] does, or null when it cannot be opened.
  static VoidCallback? opener(
    BuildContext context,
    AssistantDestination? destination,
  ) {
    if (destination == null) return null;

    final id = destination.id;
    final panel = switch (destination.page) {
      AssistantPage.user when id != null =>
        () => UserDetailsScreen.showAsSidebar(context: context, userId: id),
      AssistantPage.companyBodyguard when id != null =>
        () =>
            CompanyBodyguardReviewPanel.show(context: context, bodyguardId: id),
      AssistantPage.booking when id != null => () => BookingDetailsScreen.show(
        context: context,
        bookingId: id,
      ),
      AssistantPage.report when id != null =>
        () => UserReportDetailsScreen.show(context: context, reportId: id),
      _ => null,
    };
    if (panel != null) return panel;

    // Opens Settings on the section holding the key, not on its overview.
    if (destination.page == AssistantPage.assistantSettings) {
      return () => context.go(
        AdminSettingsScreen.route,
        extra: SettingsSectionRequest(SettingsSection.assistant),
      );
    }

    final location = locationFor(destination);
    return location == null ? null : () => context.go(location);
  }

  /// Route of a listing or settings page; null for records and unknown pages.
  static String? locationFor(AssistantDestination destination) {
    final status = destination.status;
    return switch (destination.page) {
      AssistantPage.dashboard => DashboardScreen.route,
      AssistantPage.customers => _users(UserRoleType.customer, status),
      AssistantPage.bodyguards => _users(UserRoleType.guard, status),
      AssistantPage.companies => _users(UserRoleType.company, status),
      AssistantPage.companyBodyguards => _companyBodyguards(status),
      AssistantPage.bookings => BookingsManagementScreen.location(
        BookingStatus.fromApi(status),
      ),
      AssistantPage.reports => UserReportsManagementScreen.location(
        UserReportStatus.fromApi(status),
      ),
      AssistantPage.transactions => TransactionsManagementScreen.location(
        status: TransactionStatus.fromApi(status),
        reason: TransactionReason.fromApi(destination.reason),
      ),
      AssistantPage.withdrawals => WithdrawalsManagementScreen.location(
        WithdrawalStatus.fromApi(status),
      ),
      AssistantPage.ads => PromotionsManagementScreen.location((
        status: PromotionStatus.fromApi(status),
        expired: status == _expiredAds,
      )),
      AssistantPage.helpSupport => HelpSupportManagementScreen.route,
      AssistantPage.notifications => NotificationManagementScreen.route,
      AssistantPage.adminRoles => AdminRolesManagementScreen.route,
      AssistantPage.subAdmins => SubAdminsManagementScreen.route,
      AssistantPage.settings ||
      AssistantPage.assistantSettings => AdminSettingsScreen.route,
      AssistantPage.services => ServicesManagementScreen.route,
      AssistantPage.documentTypes => DocumentTypeManagementScreen.route,
      AssistantPage.membershipPlans => MembershipPlanManagementScreen.route,
      AssistantPage.content =>
        status == null
            ? ContentManagementScreen.route
            : ContentManagementScreen.location(ContentType.fromSlug(status)),
      AssistantPage.profile => ProfileScreen.route,
      AssistantPage.user ||
      AssistantPage.companyBodyguard ||
      AssistantPage.booking ||
      AssistantPage.report ||
      AssistantPage.unknown => null,
    };
  }

  /// The ads listing's "expired" chip; not a `promotion_status` value.
  static const _expiredAds = 'EXPIRED';

  static String _users(UserRoleType role, String? status) {
    for (final listed in UsersManagementScreen.listsByRole[role]!) {
      if (listed.apiValue == status) {
        return UsersManagementScreen.location(role, listed);
      }
    }
    return UsersManagementScreen.roleLocation(role);
  }

  static String _companyBodyguards(String? status) {
    for (final UserStatus listed
        in CompanyBodyguardsManagementScreen.statuses) {
      if (listed.apiValue == status) {
        return CompanyBodyguardsManagementScreen.location(listed);
      }
    }
    return CompanyBodyguardsManagementScreen.route;
  }
}
