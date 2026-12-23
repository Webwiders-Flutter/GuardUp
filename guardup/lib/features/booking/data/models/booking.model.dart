import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/double.jsonconverter.dart';
import '/core/utils/json_converters/enum.jsonconverter.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/company/company.dart';
import '/features/rating_and_reviews/data/models/review.model.dart';
import '../enums/booking_status.enum.dart';
import 'booking_location_share.model.dart';
import 'booking_slot.model.dart';

part 'booking.model.freezed.dart';
part 'booking.model.g.dart';

BookingStatus _bookingStatusFromJson(dynamic value) =>
    const SafeEnumConverter<BookingStatus>(
      BookingStatus.values,
      defaultValue: BookingStatus.pending,
    ).fromJson(value);

String _bookingStatusToJson(BookingStatus status) => status.apiValue;

/// Model mirroring `public.bookings` along with optional embedded relations.
@freezed
abstract class BookingModel with _$BookingModel {
  const factory BookingModel({
    required String id,
    required String bookingNumber,
    required String customerId,
    @Default(<String>[]) List<String> bodyguardIds,
    String? companyId,
    String? appliedOfferId,
    @JsonKey(fromJson: _bookingStatusFromJson, toJson: _bookingStatusToJson)
    @Default(BookingStatus.pending)
    BookingStatus status,
    @DoubleConverter() @Default(0.0) double calculatedDuration,
    @Default(<double>[]) List<double> hourlyRates,
    @DoubleConverter() @Default(0.0) double subtotalAmount,
    @DoubleConverter() @Default(0.0) double discountAmount,
    @DoubleConverter() @Default(0.0) double taxPercent,
    @DoubleConverter() @Default(0.0) double taxAmount,
    @DoubleConverter() @Default(0.0) double platformCommission,
    @DoubleConverter() @Default(0.0) double platformCommissionAmount,
    @DoubleConverter() @Default(0.0) double totalAmount,
    @Default(false) bool isCompleted,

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

    /// Token of the customer's family tracking link; `null` when there is none.
    /// Written only by `create_location_view_link` / `stop_location_view_link`.
    @JsonKey(includeToJson: false) String? locationViewToken,
    required DateTime createdAt,
    DateTime? updatedAt,
    @JsonKey(includeToJson: false) List<BookingSlotModel>? slots,
    @JsonKey(includeToJson: false)
    List<BookingLocationShareModel>? locationShares,
    @JsonKey(includeToJson: false) List<BodyGuardModel>? bodyguards,
    @JsonKey(includeToJson: false) CompanyModel? company,
    @JsonKey(includeToJson: false) UserModel? customer,

    /// The customer's review; `null` until the booking is reviewed.
    @JsonKey(includeToJson: false) ReviewModel? review,
  }) = _BookingModel;

  factory BookingModel.fromJson(Map<String, dynamic> json) =>
      _$BookingModelFromJson(json);
}
