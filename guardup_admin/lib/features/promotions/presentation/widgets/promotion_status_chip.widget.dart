import 'package:flutter/material.dart';

import '/core/extensions/promotion.extension.dart';
import '/shared/widgets/misc/app_chip.dart';
import '../../data/models/promotion.model.dart';

/// Where the ad stands today (live, scheduled, off, suspended, expired).
class PromotionStatusChip extends StatelessWidget {
  const PromotionStatusChip({super.key, required this.promotion});

  final PromotionModel promotion;

  @override
  Widget build(BuildContext context) {
    final phase = promotion.phaseOn(DateTime.now());
    return AppChip(
      color: phase.color(context),
      title: phase.label,
      icon: phase.icon,
      size: AppChipSize.small,
    );
  }
}
