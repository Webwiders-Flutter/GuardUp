import 'package:freezed_annotation/freezed_annotation.dart';

/// `public.user_report_reason`.
enum UserReportReason {
  @JsonValue('HARASSMENT')
  harassment('HARASSMENT'),

  @JsonValue('FRAUD')
  fraud('FRAUD'),

  @JsonValue('NO_SHOW')
  noShow('NO_SHOW'),

  @JsonValue('UNPROFESSIONAL')
  unprofessional('UNPROFESSIONAL'),

  @JsonValue('OTHER')
  other('OTHER');

  final String apiValue;

  const UserReportReason(this.apiValue);

  String label() => switch (this) {
    UserReportReason.harassment => 'Harassment or abuse',
    UserReportReason.fraud => 'Fraud or scam',
    UserReportReason.noShow => 'Did not show up',
    UserReportReason.unprofessional => 'Unprofessional behaviour',
    UserReportReason.other => 'Something else',
  };
}
