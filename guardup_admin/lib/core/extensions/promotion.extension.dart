import '/core/extensions/datetime.extension.dart';
import '/core/extensions/timezone.extension.dart';
import '/features/promotions/data/enums/promotion_phase.enum.dart';
import '/features/promotions/data/models/promotion.model.dart';

/// Display helpers for [PromotionModel].
extension PromotionDisplay on PromotionModel {
  /// The phase on the day of [now] on the company's clock; both run dates are
  /// inclusive.
  PromotionPhase phaseOn(DateTime now) {
    final today = (company?.timezone).todayIn(now);
    if (status.isBlocked) return PromotionPhase.suspended;
    if (endDate.isBefore(today)) return PromotionPhase.expired;
    if (!status.isActive) return PromotionPhase.off;
    if (startDate.isAfter(today)) return PromotionPhase.scheduled;
    return PromotionPhase.live;
  }

  String get companyDisplayName {
    final name = company?.companyName?.trim() ?? '';
    return name.isNotEmpty ? name : 'Unknown company';
  }

  /// "7 Dec 2026 – 13 Dec 2026".
  String get runDatesLabel => '${startDate.postDate} – ${endDate.postDate}';

  /// Days the ad runs, counting both ends.
  int get durationDays => endDate.difference(startDate).inDays + 1;
}
