import 'package:freezed_annotation/freezed_annotation.dart';

part 'review.model.freezed.dart';
part 'review.model.g.dart';

/// A row of `public.reviews`: a customer's rating of one completed booking.
@freezed
abstract class ReviewModel with _$ReviewModel {
  const factory ReviewModel({
    required String id,
    required String bookingId,
    required String customerId,
    @Default('') String customerName,
    String? customerImageUrl,
    @Default(<String>[]) List<String> bodyguardIds,
    String? companyId,
    required int rating,
    String? reviewText,
    required DateTime createdAt,
    DateTime? updatedAt,
  }) = _ReviewModel;

  factory ReviewModel.fromJson(Map<String, dynamic> json) =>
      _$ReviewModelFromJson(json);
}
