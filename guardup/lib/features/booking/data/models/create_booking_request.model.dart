import '/core/constants/api/json_keys.dart';
import '/core/extensions/datetime.extension.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '/shared/widgets/booking/booking_slot_draft.dart';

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
  final String? specialInstructions;
  final List<CreateBookingSlotRequest> slots;

  Map<String, dynamic> toJson() {
    final trimmedAddress = address?.trim();
    final trimmedInstructions = specialInstructions?.trim();

    return <String, dynamic>{
      JsonKeys.customerId: customerId.trim(),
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
      if (trimmedInstructions != null && trimmedInstructions.isNotEmpty)
        JsonKeys.specialInstructions: trimmedInstructions,
    };
  }
}

/// Builds a [CreateBookingRequest] from selected [bodyguards], [slots],
/// location, and platform tax/commission percentages.
CreateBookingRequest buildCreateBookingRequest({
  required String customerId,
  required List<BodyGuardModel> bodyguards,
  String? companyId,
  required List<BookingSlotDraft> slots,
  double discountAmount = 0.0,
  double taxPercent = 0.0,
  double platformCommissionPercent = 0.0,
  String? address,
  double? latitude,
  double? longitude,
}) {
  final bodyguardIds = bodyguards.map((g) => g.id).toList();
  final hourlyRates = bodyguards.map((g) => g.hourlyRate).toList();
  final totalHours = slots.fold<double>(0.0, (sum, s) => sum + s.durationHours);
  final totalHourlyRate = hourlyRates.fold<double>(0.0, (sum, r) => sum + r);
  final subtotal = totalHourlyRate * totalHours;
  final effectiveDiscount = subtotal > discountAmount ? discountAmount : 0.0;
  final taxableAmount = subtotal - effectiveDiscount;
  final commissionAmount = taxableAmount * (platformCommissionPercent / 100.0);
  final taxAmount = (taxableAmount + commissionAmount) * (taxPercent / 100.0);
  final totalAmount = taxableAmount + commissionAmount + taxAmount;

  final slotRequests = <CreateBookingSlotRequest>[
    for (final slot in slots)
      for (final guardId in bodyguardIds)
        CreateBookingSlotRequest(
          bodyguardId: guardId,
          startDate: slot.date,
          endDate: slot.date,
          startTime: slot.startTimeSql,
          endTime: slot.endTimeSql,
          hours: slot.durationHours.toDouble(),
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
    slots: slotRequests,
  );
}
