import 'package:freezed_annotation/freezed_annotation.dart';

import '/features/users/data/models/bodyguard.model.dart';
import '/features/users/data/models/company.model.dart';
import '/features/users/data/models/user_model.dart';
import '../enums/booking_status.enum.dart';
import 'booking_slot.model.dart';

part 'booking.model.freezed.dart';
part 'booking.model.g.dart';

@freezed
sealed class BookingModel with _$BookingModel {
  const BookingModel._();

  const factory BookingModel({
    required String id,
    required String bookingNumber,
    required String customerId,
    required List<String> bodyguardIds,
    String? companyId,
    String? appliedOfferId,
    @Default(BookingStatus.pending) BookingStatus status,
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
    String? cancellationReason,
    String? cancelledBy,
    DateTime? cancelledAt,
    DateTime? createdAt,
    DateTime? updatedAt,

    // Embedded relation joins from Supabase
    UserModel? customer,
    CompanyModel? company,
    @Default([]) List<BookingSlotModel> bookingSlots,
    @Default([]) List<BodyguardModel> bodyguards,
  }) = _BookingModel;

  factory BookingModel.fromJson(Map<String, dynamic> json) =>
      _$BookingModelFromJson(json);

  int get guardCount => bodyguardIds.length;

  bool get isCompanyBooking => companyId != null && companyId!.isNotEmpty;

  String get customerDisplayName {
    if (customer != null && customer!.name.trim().isNotEmpty) {
      return customer!.name.trim();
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
