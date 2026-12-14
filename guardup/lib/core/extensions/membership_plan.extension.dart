import '/core/extensions/number.extension.dart';
import '/features/payments/data/models/membership_plan.model.dart';
import '/gen/app_localizations.dart';

/// Display helpers for [MembershipPlanModel].
extension MembershipPlanSummaryX on MembershipPlanModel {
  /// What the plan gives and costs, in one or two sentences.
  String summary(AppLocalizations l10n) {
    final price = pricePerMonth.toUsd;
    if (!hasDiscount) return l10n.planSummaryNoDiscount(name, price);

    final amount = discountType.isPercentage
        ? discount.round().percentageText
        : discount.toUsd;
    final limit = discountUpto ?? 0;
    return discountType.isPercentage && limit > 0
        ? l10n.planSummaryCapped(name, amount, limit.toUsd, price)
        : l10n.planSummary(name, amount, price);
  }
}
