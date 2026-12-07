import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/models/body_guard.model.dart';
import 'guard_distance_label.widget.dart';

/// Card showing where a bodyguard operates: the service-area address and,
/// when both positions are known, the distance from the customer.
class GuardServiceAreaCard extends StatelessWidget {
  const GuardServiceAreaCard({super.key, required this.bodyguard});

  final BodyGuardModel bodyguard;

  @override
  Widget build(BuildContext context) {
    final address = bodyguard.address?.trim() ?? '';

    return WrapperCard(
      padding: AppSpacing.lg.allPadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          QuickContainer(
            shape: QuickContainerShape.circle,
            color: context.colors.primary.withValues(alpha: 0.12),
            p: AppSpacing.sm,
            child: Icon(
              Icons.location_on_outlined,
              size: AppSizes.iconSmd,
              color: context.colors.primary,
            ),
          ),
          AppSpacing.md.w,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.serviceAreas,
                  style: context.textTheme.labelMedium?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
                AppSpacing.xxs.h,
                Text(
                  address.isNotEmpty ? address : context.l10n.notSpecified,
                  style: context.textTheme.bodyMedium?.semiBold(),
                ),
                AppSpacing.xs.h,
                GuardDistanceLabel(bodyguard: bodyguard),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
