import '/core/extensions/timezone.extension.dart';
import '/features/promotions/data/enums/promotion_phase.enum.dart';
import '/features/promotions/data/models/promotion.model.dart';

/// Display helpers for [PromotionModel].
extension PromotionModelX on PromotionModel {
  /// The phase on the day of [now] on the company's clock; both run dates are
  /// inclusive.
  PromotionPhase phaseOn(DateTime now) {
    final today = (company?.timezone).todayIn(now);
    if (status.isBlocked) return PromotionPhase.blocked;
    if (endDate.isBefore(today)) return PromotionPhase.expired;
    if (!status.isActive) return PromotionPhase.off;
    if (startDate.isAfter(today)) return PromotionPhase.scheduled;
    return PromotionPhase.live;
  }
}
