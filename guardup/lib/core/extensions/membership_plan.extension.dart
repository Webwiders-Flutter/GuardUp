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

/// What a plan's discount is, e.g. `20% off, up to $500` or `$200 off`.
extension MembershipPlanDiscountX on MembershipPlanModel {
  String discountLabel(AppLocalizations l10n) {
    final amount = discountType.isPercentage
        ? discount.round().percentageText
        : discount.toUsd;
    final limit = discountUpto ?? 0;
    return discountType.isPercentage && limit > 0
        ? l10n.discountOffUpTo(amount, limit.toUsd)
        : l10n.discountOff(amount);
  }
}
