import 'package:equatable/equatable.dart';

import '/core/constants/api/json_keys.dart';
import '../enums/user_report_reason.enum.dart';

/// Request payload for a row in `public.user_reports`.
class CreateUserReportRequest extends Equatable {
  const CreateUserReportRequest({
    required this.reporterId,
    required this.reportedUserId,
    required this.bookingId,
    required this.reason,
    this.description,
  });

  final String reporterId;
  final String reportedUserId;
  final String bookingId;
  final UserReportReason reason;
  final String? description;

  Map<String, dynamic> toJson() {
    final details = description?.trim();
    return <String, dynamic>{
      JsonKeys.reporterId: reporterId,
      JsonKeys.reportedUserId: reportedUserId,
      JsonKeys.bookingId: bookingId,
      JsonKeys.reason: reason.apiValue,
      if (details != null && details.isNotEmpty) JsonKeys.description: details,
    };
  }

  @override
  List<Object?> get props => [
    reporterId,
    reportedUserId,
    bookingId,
    reason,
    description,
  ];
}
