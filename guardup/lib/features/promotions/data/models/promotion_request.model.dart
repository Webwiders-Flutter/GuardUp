import '/core/constants/api/json_keys.dart';
import '/core/extensions/datetime.extension.dart';

/// Create / update payload for `public.promotions`.
///
/// [companyId] and the run dates are sent only when creating: the database does
/// not allow changing them. Price and status are set by the database.
class PromotionRequest {
  const PromotionRequest({
    required this.title,
    this.bannerUrl,
    this.description,
    this.companyId,
    this.startDate,
    this.endDate,
  });

  final String title;
  final String? bannerUrl;
  final String? description;
  final String? companyId;
  final DateTime? startDate;
  final DateTime? endDate;

  Map<String, dynamic> toJson() {
    final trimmedDescription = description?.trim() ?? '';
    return {
      JsonKeys.title: title.trim(),
      // Sent even when null so an edit can remove it.
      JsonKeys.bannerUrl: bannerUrl,
      // Sent even when empty so an edit can clear it.
      JsonKeys.description: trimmedDescription.isEmpty
          ? null
          : trimmedDescription,
      JsonKeys.companyId: ?companyId,
      JsonKeys.startDate: ?startDate?.yyyyMMdd,
      JsonKeys.endDate: ?endDate?.yyyyMMdd,
    };
  }
}
