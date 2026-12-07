import 'package:flutter/material.dart';

import '/core/extensions/context.extension.dart';

/// Where an ad stands today, from its status and run dates. Not stored.
enum PromotionPhase {
  live,
  scheduled,
  off,
  suspended,
  expired;

  String get label => switch (this) {
    PromotionPhase.live => 'Live',
    PromotionPhase.scheduled => 'Scheduled',
    PromotionPhase.off => 'Off',
    PromotionPhase.suspended => 'Suspended',
    PromotionPhase.expired => 'Expired',
  };

  IconData get icon => switch (this) {
    PromotionPhase.live => Icons.check_circle_outline_rounded,
    PromotionPhase.scheduled => Icons.schedule_rounded,
    PromotionPhase.off => Icons.pause_circle_outline_rounded,
    PromotionPhase.suspended => Icons.block_rounded,
    PromotionPhase.expired => Icons.timer_off_outlined,
  };

  Color color(BuildContext context) => switch (this) {
    PromotionPhase.live => context.colors.success,
    PromotionPhase.scheduled => context.colors.info,
    PromotionPhase.off => context.colors.warning,
    PromotionPhase.suspended => context.colors.error,
    PromotionPhase.expired => context.colors.onSurfaceSecondary,
  };
}
