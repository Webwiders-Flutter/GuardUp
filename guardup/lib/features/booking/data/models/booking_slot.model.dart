import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/double.jsonconverter.dart';
import '/core/utils/json_converters/time_of_day.jsonconverter.dart';
import 'billing_window.model.dart';

part 'booking_slot.model.freezed.dart';
part 'booking_slot.model.g.dart';

/// One row of `public.booking_slots`: a scheduled date/time window for a booking.
@freezed
abstract class BookingSlotModel with _$BookingSlotModel {
  const factory BookingSlotModel({
    required String id,
    required String bookingId,
    String? bodyguardId,
    required DateTime startDate,
    required DateTime endDate,
    @TimeOfDayConverter() required TimeOfDay startTime,
    @TimeOfDayConverter() required TimeOfDay endTime,
    @DoubleConverter() @Default(0.0) double hours,

    /// How [hours] were counted: the guard's working windows in the slot.
    /// Empty for bookings made before they were stored.
    @Default(<BillingWindow>[]) List<BillingWindow> billingWindows,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _BookingSlotModel;

  factory BookingSlotModel.fromJson(Map<String, dynamic> json) =>
      _$BookingSlotModelFromJson(json);
}
