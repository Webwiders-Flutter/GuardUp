import 'package:flutter/material.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '../../data/models/body_guard.model.dart';

/// The bodyguard's service-area address on a single line, cut off with an
/// ellipsis. Renders nothing without an address.
class GuardServiceAreaLabel extends StatelessWidget {
  const GuardServiceAreaLabel({super.key, required this.bodyguard});

  final BodyGuardModel bodyguard;

  @override
  Widget build(BuildContext context) {
    final address = bodyguard.address?.trim() ?? '';
    if (address.isEmpty) return const SizedBox.shrink();

    return Row(
      children: [
        Icon(
          Icons.map_outlined,
          size: AppSizes.iconXs,
          color: context.colors.onSurfaceVariant,
        ),
        AppSpacing.xxs.w,
        Expanded(
          child: Text(
            address,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelMedium?.regular().colour(
              context.colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
