import 'package:flutter/material.dart';

import '/core/constants/app_spacing.dart';
import '../../../data/models/body_guard.model.dart';
import '../guard_service_area_card.widget.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/shared/widgets/misc/app_expandable_text.dart';

/// Customer View "About" Tab: Displays operative biography content.
class CustomerGuardAboutTabWidget extends StatelessWidget {
  final String bio;
  final BodyGuardModel bodyguard;

  const CustomerGuardAboutTabWidget({
    super.key,
    required this.bio,
    required this.bodyguard,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: context.horizontalEdgeInsets,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSpacing.sm.h,
          AppExpandableText(
            text: bio.isNotEmpty ? bio : 'Professional bodyguard with certified tactical protection, executive transport, and close perimeter security experience.',
            maxLines: 6,
            style: context.textTheme.bodyMedium?.copyWith(
              height: 1.5,
              color: context.colors.onSurface.withValues(alpha: 0.85),
            ),
          ),
          AppSpacing.xl.h,
          GuardServiceAreaCard(bodyguard: bodyguard),
          AppSpacing.xxl.h,
        ],
      ),
    );
  }
}
