import 'package:freezed_annotation/freezed_annotation.dart';

/// Pages an Ask GuardUp card can open. Mirrors `Page` in
/// `supabase/functions/_shared/assistant/blocks.ts`.
enum AssistantPage {
  @JsonValue('dashboard')
  dashboard,
  @JsonValue('user')
  user,
  @JsonValue('company_bodyguard')
  companyBodyguard,
  @JsonValue('booking')
  booking,
  @JsonValue('customers')
  customers,
  @JsonValue('bodyguards')
  bodyguards,
  @JsonValue('companies')
  companies,
  @JsonValue('company_bodyguards')
  companyBodyguards,
  @JsonValue('bookings')
  bookings,
  @JsonValue('reports')
  reports,
  @JsonValue('report')
  report,
  @JsonValue('transactions')
  transactions,
  @JsonValue('withdrawals')
  withdrawals,
  @JsonValue('ads')
  ads,
  @JsonValue('help_support')
  helpSupport,
  @JsonValue('notifications')
  notifications,
  @JsonValue('settings')
  settings,
  @JsonValue('services')
  services,
  @JsonValue('document_types')
  documentTypes,
  @JsonValue('membership_plans')
  membershipPlans,
  @JsonValue('content')
  content,
  @JsonValue('admin_roles')
  adminRoles,
  @JsonValue('sub_admins')
  subAdmins,
  @JsonValue('profile')
  profile,
  @JsonValue('assistant_settings')
  assistantSettings,

  /// A page this build does not know; no button is shown for it.
  unknown,
}
