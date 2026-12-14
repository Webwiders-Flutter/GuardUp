import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/double.jsonconverter.dart';
import '/features/users/data/models/company.model.dart';
import '../enums/promotion_status.enum.dart';

part 'promotion.model.freezed.dart';
part 'promotion.model.g.dart';

/// A row of `public.promotions` with the company embed of
/// [PromotionRepository]'s select.
@freezed
abstract class PromotionModel with _$PromotionModel {
  const factory PromotionModel({
    required String id,
    required String companyId,

    /// `null` for an ad without a picture.
    String? bannerUrl,
    required String title,
    String? description,

    /// First and last day the ad runs, both inclusive.
    required DateTime startDate,
    required DateTime endDate,
    @DoubleConverter() @Default(0.0) double amount,
    @Default(PromotionStatus.deactive)
    @JsonKey(unknownEnumValue: PromotionStatus.deactive)
    PromotionStatus status,

    /// Why an admin suspended the ad; null unless blocked.
    String? suspensionReason,
    DateTime? createdAt,
    DateTime? updatedAt,
    CompanyModel? company,
  }) = _PromotionModel;

  factory PromotionModel.fromJson(Map<String, dynamic> json) =>
      _$PromotionModelFromJson(json);
}
