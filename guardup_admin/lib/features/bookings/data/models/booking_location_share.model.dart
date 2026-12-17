import 'package:freezed_annotation/freezed_annotation.dart';

part 'booking_location_share.model.freezed.dart';
part 'booking_location_share.model.g.dart';

/// A row of `public.booking_location_shares`.
@freezed
abstract class BookingLocationShareModel with _$BookingLocationShareModel {
  const factory BookingLocationShareModel({
    required String id,
    required String bookingId,
    required String bodyguardId,
    double? lat,
    double? lng,
    double? accuracy,
    DateTime? positionUpdatedAt,
    DateTime? expiresAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _BookingLocationShareModel;

  factory BookingLocationShareModel.fromJson(Map<String, dynamic> json) =>
      _$BookingLocationShareModelFromJson(json);
}
