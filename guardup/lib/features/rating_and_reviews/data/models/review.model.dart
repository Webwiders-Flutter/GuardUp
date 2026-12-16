import 'package:freezed_annotation/freezed_annotation.dart';

part 'review.model.freezed.dart';
part 'review.model.g.dart';

/// Model mirroring `public.reviews`: a customer's rating of one completed
/// booking. Every guard on the booking (and its company) received it.
@freezed
abstract class ReviewModel with _$ReviewModel {
  const factory ReviewModel({
    required String id,
    required String bookingId,
    required String customerId,

    /// The reviewer's name and photo when the review was written.
    @Default('') String customerName,
    String? customerImageUrl,
    @Default(<String>[]) List<String> bodyguardIds,
    String? companyId,

    /// 1 to 5.
    required int rating,
    String? reviewText,
    required DateTime createdAt,
    DateTime? updatedAt,
  }) = _ReviewModel;

  factory ReviewModel.fromJson(Map<String, dynamic> json) =>
      _$ReviewModelFromJson(json);
}
