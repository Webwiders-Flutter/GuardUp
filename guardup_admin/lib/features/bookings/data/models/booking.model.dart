import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/double.jsonconverter.dart';
import '/features/users/data/models/bodyguard.model.dart';
import '/features/users/data/models/company.model.dart';
import '/features/users/data/models/user_model.dart';
import '../enums/booking_status.enum.dart';
import 'booking_slot.model.dart';

part 'booking.model.freezed.dart';
part 'booking.model.g.dart';

/// A row of `public.bookings` with the embeds of [BookingRepository]'s
/// select: the customer, the company, the slots and the assigned bodyguards.
@freezed
abstract class BookingModel with _$BookingModel {
  const factory BookingModel({
    required String id,
    required String bookingNumber,
    required String customerId,

    /// `public.bodyguards(id)` of every assigned bodyguard.
    @Default(<String>[]) List<String> bodyguardIds,

    /// `public.companies(id)` when booked through a company.
    String? companyId,
    String? appliedOfferId,
    @Default(BookingStatus.pending)
    @JsonKey(unknownEnumValue: BookingStatus.pending)
    BookingStatus status,
    required double calculatedDuration,
    required List<double> hourlyRates,
    @Default(0.0) double subtotalAmount,
    @Default(0.0) double discountAmount,
    @Default(0.0) double taxPercent,
    @Default(0.0) double taxAmount,
    @Default(0.0) double platformCommission,
    @Default(0.0) double platformCommissionAmount,
    required double totalAmount,
    String? address,
    double? latitude,
    double? longitude,
    String? specialInstructions,
    String? rejectionReason,
    String? cancellationReason,
    String? rejectionReason,
    String? cancelledBy,
    DateTime? cancelledAt,
    DateTime? createdAt,
    DateTime? updatedAt,

    /// Computed field: true when a CONFIRMED booking has all slots ended (migration 20261130000004).
    @Default(false) bool isCompleted,

    /// Computed field: basic customer display info without requiring public.users access (migration 20261130000006).
    Map<String, dynamic>? customerInfo,

    // Embedded relation joins from Supabase
    UserModel? customer,
    CompanyModel? company,
    @Default(<BookingSlotModel>[]) List<BookingSlotModel> bookingSlots,

    /// Filled by the repository from [bodyguardIds].
    @Default(<BodyguardModel>[]) List<BodyguardModel> bodyguards,
  }) = _BookingModel;

  factory BookingModel.fromJson(Map<String, dynamic> json) =>
      _$BookingModelFromJson(json);

  int get guardCount => bodyguardIds.length;

  bool get isCompanyBooking => companyId != null && companyId!.isNotEmpty;

  String get customerDisplayName {
    if (customer != null && customer!.name.trim().isNotEmpty) {
      return customer!.name.trim();
    }
    final infoName = customerInfo?['name'] as String?;
    if (infoName != null && infoName.trim().isNotEmpty) {
      return infoName.trim();
    }
    return customer?.email ?? 'Unknown Customer';
  }

  String get companyDisplayName {
    if (company?.companyName != null &&
        company!.companyName!.trim().isNotEmpty) {
      return company!.companyName!.trim();
    }
    return 'Independent';
  }
}
