import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import 'permission_action.enum.dart';

/// A part of the admin panel a permission can be granted on
/// (`public.permission_resource`).
///
/// Adding a resource = a new value in the database enum (migration), here, and
/// the `permission` of the matching [AdminNavItem].
enum PermissionResource {
  @JsonValue('DASHBOARD')
  dashboard('DASHBOARD'),

  @JsonValue('USERS')
  users('USERS'),

  @JsonValue('BOOKINGS')
  bookings('BOOKINGS'),

  @JsonValue('TRANSACTIONS')
  transactions('TRANSACTIONS'),

  @JsonValue('REPORTS')
  reports('REPORTS'),

  @JsonValue('REVIEWS')
  reviews('REVIEWS'),

  @JsonValue('PROMOTIONS')
  promotions('PROMOTIONS'),

  @JsonValue('SERVICES')
  services('SERVICES'),

  @JsonValue('DOCUMENT_TYPES')
  documentTypes('DOCUMENT_TYPES'),

  @JsonValue('MEMBERSHIP_PLANS')
  membershipPlans('MEMBERSHIP_PLANS'),

  @JsonValue('LEGAL_CONTENT')
  legalContent('LEGAL_CONTENT'),

  @JsonValue('NOTIFICATIONS')
  notifications('NOTIFICATIONS'),

  @JsonValue('SUPPORT')
  support('SUPPORT'),

  @JsonValue('SETTINGS')
  settings('SETTINGS'),

  @JsonValue('PROFILE')
  profile('PROFILE'),

  @JsonValue('WITHDRAWALS')
  withdrawals('WITHDRAWALS');

  const PermissionResource(this.apiValue);

  /// Value stored in the database.
  final String apiValue;

  String get label {
    switch (this) {
      case PermissionResource.dashboard:
        return 'Dashboard';
      case PermissionResource.users:
        return 'Users';
      case PermissionResource.bookings:
        return 'Bookings';
      case PermissionResource.transactions:
        return 'Transactions';
      case PermissionResource.reports:
        return 'Reports';
      case PermissionResource.reviews:
        return 'Reviews';
      case PermissionResource.promotions:
        return 'Advertisements';
      case PermissionResource.services:
        return 'Services';
      case PermissionResource.documentTypes:
        return 'Document Types';
      case PermissionResource.membershipPlans:
        return 'Membership Plans';
      case PermissionResource.legalContent:
        return 'Policies & Content';
      case PermissionResource.notifications:
        return 'Notifications';
      case PermissionResource.support:
        return 'Help & Support';
      case PermissionResource.settings:
        return 'Settings';
      case PermissionResource.profile:
        return 'My Account';
      case PermissionResource.withdrawals:
        return 'Withdrawals';
    }
  }

  String get description {
    switch (this) {
      case PermissionResource.dashboard:
        return 'Platform overview and key metrics';
      case PermissionResource.users:
        return 'Customers, bodyguards, companies and their documents';
      case PermissionResource.bookings:
        return 'Bookings and dispatch audit. Edit also unlocks the booking settings';
      case PermissionResource.transactions:
        return 'Payments, refunds and earnings. Edit also unlocks fee and withdrawal settings';
      case PermissionResource.reports:
        return 'User reports and their review';
      case PermissionResource.reviews:
        return 'Ratings and reviews';
      case PermissionResource.promotions:
        return 'Company banner advertisements';
      case PermissionResource.services:
        return 'Protection services catalog';
      case PermissionResource.documentTypes:
        return 'Verification documents per user role';
      case PermissionResource.membershipPlans:
        return 'Customer membership tiers and pricing';
      case PermissionResource.legalContent:
        return 'Terms, privacy policy, FAQs and other pages';
      case PermissionResource.notifications:
        return 'Platform push notifications';
      case PermissionResource.support:
        return 'Contact requests from the apps';
      case PermissionResource.settings:
        return 'Platform preferences and configuration';
      case PermissionResource.profile:
        return 'Their own account page. Edit lets them change their name, email and phone';
      case PermissionResource.withdrawals:
        return 'Guard and company payout requests. Edit lets them accept or reject a request';
    }
  }

  IconData get icon {
    switch (this) {
      case PermissionResource.dashboard:
        return Icons.space_dashboard_outlined;
      case PermissionResource.users:
        return Icons.people_outline_rounded;
      case PermissionResource.bookings:
        return Icons.calendar_month_outlined;
      case PermissionResource.transactions:
        return Icons.receipt_long_outlined;
      case PermissionResource.reports:
        return Icons.flag_outlined;
      case PermissionResource.reviews:
        return Icons.star_outline_rounded;
      case PermissionResource.promotions:
        return Icons.campaign_outlined;
      case PermissionResource.services:
        return Icons.shield_outlined;
      case PermissionResource.documentTypes:
        return Icons.description_outlined;
      case PermissionResource.membershipPlans:
        return Icons.workspace_premium_outlined;
      case PermissionResource.legalContent:
        return Icons.article_outlined;
      case PermissionResource.notifications:
        return Icons.notifications_outlined;
      case PermissionResource.support:
        return Icons.support_agent_rounded;
      case PermissionResource.settings:
        return Icons.tune_rounded;
      case PermissionResource.profile:
        return Icons.account_circle_outlined;
      case PermissionResource.withdrawals:
        return Icons.account_balance_outlined;
    }
  }

  /// The actions the admin panel offers for this resource, in display order.
  /// [PermissionAction.read] is always first. The database accepts any
  /// combination, but the panel has no screen for the others.
  List<PermissionAction> get actions {
    const read = PermissionAction.read;
    const create = PermissionAction.create;
    const update = PermissionAction.update;
    const delete = PermissionAction.delete;

    switch (this) {
      // Read-only in the admin panel.
      case PermissionResource.dashboard:
      case PermissionResource.reviews:
        return const [read];
      // No editing screen of their own, but Edit also unlocks their tabs on
      // the Settings page (booking rules, fees and withdrawals).
      case PermissionResource.transactions:
      case PermissionResource.bookings:
      case PermissionResource.reports:
      case PermissionResource.settings:
      case PermissionResource.profile:
      case PermissionResource.withdrawals:
        return const [read, update];
      case PermissionResource.users:
      case PermissionResource.support:
        return const [read, update, delete];
      case PermissionResource.notifications:
        return const [read, create, delete];
      case PermissionResource.promotions:
      case PermissionResource.services:
      case PermissionResource.documentTypes:
      case PermissionResource.membershipPlans:
      case PermissionResource.legalContent:
        return const [read, create, update, delete];
    }
  }
}
