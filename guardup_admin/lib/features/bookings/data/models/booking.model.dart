import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/double.jsonconverter.dart';
import '/features/users/data/models/bodyguard.model.dart';
import '/features/users/data/models/company.model.dart';
import '/features/users/data/models/review.model.dart';
import '/features/users/data/models/user_model.dart';
import '../enums/booking_status.enum.dart';
import 'booking_location_share.model.dart';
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

    /// `is_completed` computed field: CONFIRMED and every slot has ended.
    @Default(false) bool isCompleted,
    @DoubleConverter() @Default(0.0) double calculatedDuration,
    @Default(<double>[]) List<double> hourlyRates,
    @DoubleConverter() @Default(0.0) double subtotalAmount,
    @DoubleConverter() @Default(0.0) double discountAmount,
    @DoubleConverter() @Default(0.0) double taxPercent,
    @DoubleConverter() @Default(0.0) double taxAmount,
    @DoubleConverter() @Default(0.0) double platformCommission,
    @DoubleConverter() @Default(0.0) double platformCommissionAmount,
    @DoubleConverter() @Default(0.0) double totalAmount,

    /// IANA zone of the booking location; slot times are local to it.
    String? timezone,
    String? address,
    double? latitude,
    double? longitude,
    String? specialInstructions,
    String? rejectionReason,
    String? cancellationReason,
    String? cancelledBy,
    DateTime? cancelledAt,
    DateTime? createdAt,
    DateTime? updatedAt,

    // Embeds (see BookingRepository)
    UserModel? customer,
    CompanyModel? company,
    ReviewModel? review,
    @Default(<BookingSlotModel>[]) List<BookingSlotModel> bookingSlots,
    @Default(<BookingLocationShareModel>[])
    List<BookingLocationShareModel> locationShares,

    /// Filled by the repository from [bodyguardIds].
    @Default(<BodyguardModel>[]) List<BodyguardModel> bodyguards,
  }) = _BookingModel;

  factory BookingModel.fromJson(Map<String, dynamic> json) =>
      _$BookingModelFromJson(json);
}
