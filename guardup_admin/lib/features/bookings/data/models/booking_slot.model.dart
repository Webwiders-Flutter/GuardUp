import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/double.jsonconverter.dart';
import '/core/utils/json_converters/time_of_day.jsonconverter.dart';
import '/features/users/data/models/bodyguard.model.dart';
import 'billing_window.model.dart';

part 'booking_slot.model.freezed.dart';
part 'booking_slot.model.g.dart';

/// A row of `public.booking_slots`, with its bodyguard embedded.
@freezed
abstract class BookingSlotModel with _$BookingSlotModel {
  const factory BookingSlotModel({
    required String id,
    required String bookingId,
    String? bodyguardId,

    /// `DATE`: parsed as local midnight.
    required DateTime startDate,
    required DateTime endDate,

    /// `TIME` (`HH:mm:ss`).
    @TimeOfDayConverter() required TimeOfDay startTime,
    @TimeOfDayConverter() required TimeOfDay endTime,
    @DoubleConverter() @Default(0.0) double hours,
    @Default(<BillingWindow>[]) List<BillingWindow> billingWindows,
    DateTime? createdAt,
    DateTime? updatedAt,
    BodyguardModel? bodyguard,
  }) = _BookingSlotModel;

  factory BookingSlotModel.fromJson(Map<String, dynamic> json) =>
      _$BookingSlotModelFromJson(json);
}
