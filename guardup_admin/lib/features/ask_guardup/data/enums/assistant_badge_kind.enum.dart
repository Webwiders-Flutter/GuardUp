import 'package:freezed_annotation/freezed_annotation.dart';

/// Which status enum an Ask GuardUp badge value belongs to.
enum AssistantBadgeKind {
  @JsonValue('user_status')
  userStatus,
  @JsonValue('booking_status')
  bookingStatus,
  @JsonValue('document_status')
  documentStatus,
  @JsonValue('support_status')
  supportStatus,
  @JsonValue('report_status')
  reportStatus,
  @JsonValue('transaction_status')
  transactionStatus,
  @JsonValue('withdrawal_status')
  withdrawalStatus,
  unknown,
}
