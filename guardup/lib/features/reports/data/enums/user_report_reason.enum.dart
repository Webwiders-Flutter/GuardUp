/// Why a user is reported (`public.user_report_reason`).
enum UserReportReason {
  harassment('HARASSMENT'),
  fraud('FRAUD'),
  noShow('NO_SHOW'),
  unprofessional('UNPROFESSIONAL'),
  other('OTHER');

  final String apiValue;

  const UserReportReason(this.apiValue);
}
