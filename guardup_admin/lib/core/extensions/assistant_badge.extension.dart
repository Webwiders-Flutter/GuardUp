import 'package:flutter/widgets.dart';

import '/features/ask_guardup/data/models/assistant_block.model.dart';
import '/features/bookings/data/enums/booking_status.enum.dart';
import '/features/help-support/data/enums/contact_us_status.enum.dart';
import '/features/reports/data/enums/user_report_status.enum.dart';
import '/features/transactions/data/enums/transaction_status.enum.dart';
import '/features/users/data/enums/user_status.enum.dart';
import '/features/users/data/enums/verification_status.enum.dart';
import '/features/withdrawals/data/enums/withdrawal_status.enum.dart';

extension AssistantBadgeX on AssistantBadge {
  /// Label and color from the matching status enum, so a card reads like the
  /// rest of the panel. Null for a kind or value this build does not know.
  ({String label, Color color})? display(BuildContext context) {
    switch (kind) {
      case AssistantBadgeKind.userStatus:
        for (final status in UserStatus.values) {
          if (status.apiValue == value) {
            return (label: status.label(), color: status.color(context));
          }
        }
      case AssistantBadgeKind.bookingStatus:
        final status = BookingStatus.fromApi(value);
        if (status != null) {
          return (label: status.label(), color: status.color(context));
        }
      case AssistantBadgeKind.documentStatus:
        for (final status in VerificationStatus.values) {
          if (status.apiValue == value) {
            return (label: status.label(), color: status.color(context));
          }
        }
      case AssistantBadgeKind.supportStatus:
        for (final status in ContactUsStatus.values) {
          if (status.apiValue == value) {
            return (label: status.label(), color: status.color(context));
          }
        }
      case AssistantBadgeKind.reportStatus:
        final status = UserReportStatus.fromApi(value);
        if (status != null) {
          return (label: status.label(), color: status.color(context));
        }
      case AssistantBadgeKind.transactionStatus:
        final status = TransactionStatus.fromApi(value);
        if (status != null) {
          return (label: status.label, color: status.color(context));
        }
      case AssistantBadgeKind.withdrawalStatus:
        final status = WithdrawalStatus.fromApi(value);
        if (status != null) {
          return (label: status.label, color: status.color(context));
        }
      case AssistantBadgeKind.unknown:
        break;
    }
    return null;
  }
}
