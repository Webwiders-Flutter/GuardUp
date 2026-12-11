import '/gen/app_localizations.dart';
import 'promotion_status.enum.dart';

/// Tabs of the company's ad list.
enum PromotionTab {
  /// Non-expired ads (active, switched off, or suspended/blocked).
  current,

  /// Past its end date (suspended ads stay under [current]).
  expired;

  /// The tab a running ad with [status] belongs to.
  static PromotionTab forStatus(PromotionStatus status) => PromotionTab.current;

  String label(AppLocalizations l10n) => switch (this) {
    PromotionTab.current => l10n.promotionTabCurrent,
    PromotionTab.expired => l10n.promotionPhaseExpired,
  };

  String emptyMessage(AppLocalizations l10n) => switch (this) {
    PromotionTab.current => l10n.noActiveAds,
    PromotionTab.expired => l10n.noExpiredAds,
  };
}
