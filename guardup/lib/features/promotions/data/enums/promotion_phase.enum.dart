import 'package:flutter/material.dart';

import '/core/extensions/context.extension.dart';
import '/gen/app_localizations.dart';

/// Where an ad stands today, from its status and run dates. Not stored.
enum PromotionPhase {
  live,
  scheduled,
  expired,
  off,
  blocked;

  String label(AppLocalizations l10n) => switch (this) {
    PromotionPhase.live => l10n.promotionPhaseLive,
    PromotionPhase.scheduled => l10n.promotionPhaseScheduled,
    PromotionPhase.expired => l10n.promotionPhaseExpired,
    PromotionPhase.off => l10n.promotionPhaseOff,
    PromotionPhase.blocked => l10n.promotionPhaseBlocked,
  };

  Color color(BuildContext context) => switch (this) {
    PromotionPhase.live => context.colors.success,
    PromotionPhase.scheduled => context.colors.info,
    PromotionPhase.off => context.colors.warning,
    PromotionPhase.expired => context.colors.outline,
    PromotionPhase.blocked => context.colors.error,
  };

  /// Whether the company can still edit the ad or switch it on and off.
  bool get isManageable =>
      this != PromotionPhase.expired && this != PromotionPhase.blocked;
}
