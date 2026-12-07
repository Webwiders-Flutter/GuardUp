import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_layout.dart';
import '/core/constants/app_radius.dart';
import '/core/extensions/context.extension.dart';

/// An icon on a soft tinted square, the visual anchor of details views.
class AppIconBox extends StatelessWidget {
  const AppIconBox({super.key, required this.icon, this.color});

  final IconData icon;

  /// Defaults to `context.colors.primary`.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final accent = color ?? context.colors.primary;

    return QuickContainer(
      w: AppLayout.detailIconBoxSize,
      h: AppLayout.detailIconBoxSize,
      radius: AppRadius.md,
      alignment: Alignment.center,
      color: accent.withValues(alpha: 0.12),
      child: Icon(icon, size: AppLayout.iconMd, color: accent),
    );
  }
}
