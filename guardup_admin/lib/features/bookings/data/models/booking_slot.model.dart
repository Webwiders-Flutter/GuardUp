import 'package:freezed_annotation/freezed_annotation.dart';

import '/features/users/data/models/bodyguard.model.dart';

part 'booking_slot.model.freezed.dart';
part 'booking_slot.model.g.dart';

@freezed
sealed class BookingSlotModel with _$BookingSlotModel {
  const BookingSlotModel._();

  const factory BookingSlotModel({
    required String id,
    required String bookingId,
    String? bodyguardId,
    required String startDate,
    required String endDate,
    required String startTime,
    required String endTime,
    required double hours,
    DateTime? createdAt,
    DateTime? updatedAt,
    BodyguardModel? bodyguard,
  }) = _BookingSlotModel;

  factory BookingSlotModel.fromJson(Map<String, dynamic> json) =>
      _$BookingSlotModelFromJson(json);

  String get timeRangeLabel {
    // Strips seconds if present (HH:mm:ss -> HH:mm)
    final sTime = startTime.length > 5 ? startTime.substring(0, 5) : startTime;
    final eTime = endTime.length > 5 ? endTime.substring(0, 5) : endTime;
    return '$sTime - $eTime';
  }

  String get dateRangeLabel {
    if (startDate == endDate) {
      return startDate;
    }
    return '$startDate to $endDate';
  }
}
