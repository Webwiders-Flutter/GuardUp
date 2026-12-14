import '/core/constants/api/json_keys.dart';
import '/core/extensions/datetime.extension.dart';
import '../enums/promotion_status.enum.dart';

/// Payload for an ad the admin publishes for a company. No fee is charged.
class PromotionRequest {
  const PromotionRequest({
    required this.companyId,
    required this.title,
    required this.startDate,
    required this.endDate,
    this.description,
  });

  /// `companies.id`.
  final String companyId;
  final String title;
  final String? description;

  /// First and last day the ad runs, both inclusive.
  final DateTime startDate;
  final DateTime endDate;

  /// The banner is uploaded while saving, so its link is passed in here.
  Map<String, dynamic> toJson({required String bannerUrl}) {
    final text = description?.trim() ?? '';

    return <String, dynamic>{
      JsonKeys.companyId: companyId,
      JsonKeys.bannerUrl: bannerUrl,
      JsonKeys.title: title.trim(),
      JsonKeys.description: text.isEmpty ? null : text,
      JsonKeys.startDate: startDate.yyyyMMdd,
      JsonKeys.endDate: endDate.yyyyMMdd,
      // Left out, the database would charge the current `ad_fee`.
      JsonKeys.amount: 0,
      JsonKeys.status: PromotionStatus.active.apiValue,
    };
  }
}
