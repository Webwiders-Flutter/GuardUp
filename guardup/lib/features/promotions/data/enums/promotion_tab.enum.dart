import '/gen/app_localizations.dart';
import 'promotion_status.enum.dart';

/// Tabs of the company's ad list.
enum PromotionTab {
  /// Switched on and not past its end date (live or scheduled).
  active,

  /// Switched off by the company, or blocked by an admin.
  off,

  /// Past its end date (blocked ads stay under [off]).
  expired;

  /// The tab a running ad with [status] belongs to.
  static PromotionTab forStatus(PromotionStatus status) =>
      status.isActive ? PromotionTab.active : PromotionTab.off;

  String label(AppLocalizations l10n) => switch (this) {
    PromotionTab.active => l10n.promotionTabActive,
    PromotionTab.off => l10n.promotionPhaseOff,
    PromotionTab.expired => l10n.promotionPhaseExpired,
  };

  String emptyMessage(AppLocalizations l10n) => switch (this) {
    PromotionTab.active => l10n.noActiveAds,
    PromotionTab.off => l10n.noOffAds,
    PromotionTab.expired => l10n.noExpiredAds,
  };
}
