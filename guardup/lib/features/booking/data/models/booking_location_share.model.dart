import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/enum.jsonconverter.dart';
import '../enums/shared_location_status.enum.dart';

part 'booking_location_share.model.freezed.dart';
part 'booking_location_share.model.g.dart';

/// Unknown values fall back to `paused`: nothing is shared.
SharedLocationStatus _statusFromJson(dynamic value) =>
    const SafeEnumConverter<SharedLocationStatus>(
      SharedLocationStatus.values,
      defaultValue: SharedLocationStatus.paused,
    ).fromJson(value);

String _statusToJson(SharedLocationStatus status) => status.apiValue;

/// Model mirroring `public.booking_location_shares`: one guard's live location
/// sharing on one booking (request status, rejection reason, latest position).
///
/// Read-only for the apps: changes go through the `request_location_share`,
/// `respond_location_share` and `push_my_location` functions. The row stops
/// changing at [expiresAt] (end of the booking's last slot).
@freezed
abstract class BookingLocationShareModel with _$BookingLocationShareModel {
  const factory BookingLocationShareModel({
    required String id,
    required String bookingId,
    required String bodyguardId,
    @JsonKey(fromJson: _statusFromJson, toJson: _statusToJson)
    @Default(SharedLocationStatus.paused)
    SharedLocationStatus status,
    String? reason,
    double? lat,
    double? lng,
    double? accuracy,
    DateTime? positionUpdatedAt,
    required DateTime expiresAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _BookingLocationShareModel;

  factory BookingLocationShareModel.fromJson(Map<String, dynamic> json) =>
      _$BookingLocationShareModelFromJson(json);
}
