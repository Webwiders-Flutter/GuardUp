import 'package:lat_lng_to_timezone/lat_lng_to_timezone.dart';

import '/core/constants/api/json_keys.dart';
import '/core/extensions/datetime.extension.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '../enums/booking_status.enum.dart';
import 'booking_period.model.dart';

/// Request payload for inserting a row into `public.booking_slots`.
class CreateBookingSlotRequest {
  const CreateBookingSlotRequest({
    this.bodyguardId,
    required this.startDate,
    required this.endDate,
    required this.startTime,
    required this.endTime,
    required this.hours,
  });

  final String? bodyguardId;
  final DateTime startDate;
  final DateTime endDate;
  final String startTime;
  final String endTime;
  final double hours;

  Map<String, dynamic> toJson(String bookingId) => <String, dynamic>{
    JsonKeys.bookingId: bookingId,
    if (bodyguardId != null && bodyguardId!.trim().isNotEmpty)
      JsonKeys.bodyguardId: bodyguardId!.trim(),
    JsonKeys.startDate: startDate.yyyyMMdd,
    JsonKeys.endDate: endDate.yyyyMMdd,
    JsonKeys.startTime: startTime.trim(),
    JsonKeys.endTime: endTime.trim(),
    JsonKeys.hours: hours,
  };
}

/// Request payload for creating a booking in `public.bookings` and its slots.
class CreateBookingRequest {
  const CreateBookingRequest({
    required this.customerId,
    required this.bodyguardIds,
    this.companyId,
    this.appliedOfferId,
    required this.calculatedDuration,
    required this.hourlyRates,
    required this.subtotalAmount,
    this.discountAmount = 0.0,
    this.taxPercent = 0.0,
    this.taxAmount = 0.0,
    this.platformCommission = 0.0,
    this.platformCommissionAmount = 0.0,
    required this.totalAmount,
    this.address,
    this.latitude,
    this.longitude,
    this.timezone,
    this.specialInstructions,
    required this.slots,
  });

  final String customerId;
  final List<String> bodyguardIds;
  final String? companyId;
  final String? appliedOfferId;
  final double calculatedDuration;
  final List<double> hourlyRates;
  final double subtotalAmount;
  final double discountAmount;
  final double taxPercent;
  final double taxAmount;
  final double platformCommission;
  final double platformCommissionAmount;
  final double totalAmount;
  final String? address;
  final double? latitude;
  final double? longitude;

  /// IANA time zone of the booking location; slot times are local to it.
  final String? timezone;
  final String? specialInstructions;
  final List<CreateBookingSlotRequest> slots;

  Map<String, dynamic> toJson() {
    final trimmedAddress = address?.trim();
    final trimmedInstructions = specialInstructions?.trim();

    return <String, dynamic>{
      JsonKeys.customerId: customerId.trim(),
      JsonKeys.status: BookingStatus.paymentPending.apiValue,
      JsonKeys.bodyguardIds: bodyguardIds,
      if (companyId != null && companyId!.trim().isNotEmpty)
        JsonKeys.companyId: companyId!.trim(),
      if (appliedOfferId != null && appliedOfferId!.trim().isNotEmpty)
        JsonKeys.appliedOfferId: appliedOfferId!.trim(),
      JsonKeys.calculatedDuration: calculatedDuration,
      JsonKeys.hourlyRates: hourlyRates,
      JsonKeys.subtotalAmount: subtotalAmount,
      JsonKeys.discountAmount: discountAmount,
      JsonKeys.taxPercent: taxPercent,
      JsonKeys.taxAmount: taxAmount,
      JsonKeys.platformCommission: platformCommission,
      JsonKeys.platformCommissionAmount: platformCommissionAmount,
      JsonKeys.totalAmount: totalAmount,
      if (trimmedAddress != null && trimmedAddress.isNotEmpty)
        JsonKeys.address: trimmedAddress,
      if (latitude != null) JsonKeys.latitude: latitude,
      if (longitude != null) JsonKeys.longitude: longitude,
      if (timezone != null) JsonKeys.timezone: timezone,
      if (trimmedInstructions != null && trimmedInstructions.isNotEmpty)
        JsonKeys.specialInstructions: trimmedInstructions,
    };
  }
}

/// IANA time zone at the coordinates, or `null` when it cannot be determined
/// (the database then applies its default).
String? _timezoneAt(double? latitude, double? longitude) {
  if (latitude == null || longitude == null) return null;
  final zone = latLngToTimezoneString(latitude, longitude);
  // The package returns "unknown" for points it does not cover.
  return zone.contains('/') ? zone : null;
}

/// Builds a [CreateBookingRequest] for [bodyguards] over [period], with one slot
/// row per guard and day. Takes the
/// location, and platform tax/commission percentages.
CreateBookingRequest buildCreateBookingRequest({
  required String customerId,
  required List<BodyGuardModel> bodyguards,
  String? companyId,
  required BookingPeriod period,
  double discountAmount = 0.0,
  double taxPercent = 0.0,
  double platformCommissionPercent = 0.0,
  String? address,
  double? latitude,
  double? longitude,
}) {
  final bodyguardIds = bodyguards.map((g) => g.id).toList();
  final hourlyRates = bodyguards.map((g) => g.hourlyRate).toList();
  final totalHours = period.totalHours.toDouble();
  final totalHourlyRate = hourlyRates.fold<double>(0.0, (sum, r) => sum + r);
  final subtotal = totalHourlyRate * totalHours;
  final effectiveDiscount = subtotal > discountAmount ? discountAmount : 0.0;
  final taxableAmount = subtotal - effectiveDiscount;
  final commissionAmount = taxableAmount * (platformCommissionPercent / 100.0);
  final taxAmount = taxableAmount * (taxPercent / 100.0);
  final totalAmount = taxableAmount + taxAmount;

  final slotRequests = <CreateBookingSlotRequest>[
    for (final shift in period.shifts)
      for (final guardId in bodyguardIds)
        CreateBookingSlotRequest(
          bodyguardId: guardId,
          startDate: shift.date,
          // The next day for a night shift.
          endDate: DateTime(shift.end.year, shift.end.month, shift.end.day),
          startTime: '${shift.start.time24h}:00',
          endTime: '${shift.end.time24h}:00',
          hours: period.dailyHours.toDouble(),
        ),
  ];

  return CreateBookingRequest(
    customerId: customerId,
    bodyguardIds: bodyguardIds,
    companyId: companyId,
    calculatedDuration: totalHours,
    hourlyRates: hourlyRates,
    subtotalAmount: subtotal,
    discountAmount: effectiveDiscount,
    taxPercent: taxPercent,
    taxAmount: taxAmount,
    platformCommission: platformCommissionPercent,
    platformCommissionAmount: commissionAmount,
    totalAmount: totalAmount,
    address: address,
    latitude: latitude,
    longitude: longitude,
    timezone: _timezoneAt(latitude, longitude),
    slots: slotRequests,
  );
}
