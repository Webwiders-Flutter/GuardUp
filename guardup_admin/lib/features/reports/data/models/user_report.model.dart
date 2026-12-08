import 'package:freezed_annotation/freezed_annotation.dart';

import '/features/bookings/data/models/booking.model.dart';
import '/features/users/data/models/user_model.dart';
import '../enums/user_report_reason.enum.dart';
import '../enums/user_report_status.enum.dart';

part 'user_report.model.freezed.dart';
part 'user_report.model.g.dart';

/// A row of `public.user_reports` with the embeds of [UserReportRepository]'s
/// select. The ids are null once the account or booking is deleted.
@freezed
abstract class UserReportModel with _$UserReportModel {
  const factory UserReportModel({
    required String id,
    String? reporterId,
    String? reportedUserId,
    String? bookingId,
    @Default(UserReportReason.other)
    @JsonKey(unknownEnumValue: UserReportReason.other)
    UserReportReason reason,
    @Default(UserReportStatus.pending)
    @JsonKey(unknownEnumValue: UserReportStatus.pending)
    UserReportStatus status,
    String? description,
    String? adminNote,
    DateTime? createdAt,
    DateTime? updatedAt,

    // Embeds
    UserModel? reporter,
    UserModel? reported,
    BookingModel? booking,
  }) = _UserReportModel;

  factory UserReportModel.fromJson(Map<String, dynamic> json) =>
      _$UserReportModelFromJson(json);
}
