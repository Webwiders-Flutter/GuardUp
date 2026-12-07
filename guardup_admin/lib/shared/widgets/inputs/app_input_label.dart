import 'package:flutter/material.dart';

import '/core/constants/app_layout.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/spacing.extension.dart';
import '../../../core/extensions/context.extension.dart';
import '../../../core/extensions/textstyle_extension.dart';

class AppFieldLabel extends StatelessWidget {
  final String text;
  final bool isRequired;
  final bool isOptional;
  final TextStyle? labelStyle;

  /// When set, an "i" icon after the label shows this text on hover or tap.
  final String? tooltip;

  const AppFieldLabel({
    super.key,
    required this.text,
    this.labelStyle,
    this.tooltip,
    this.isOptional = false,
    this.isRequired = false,
  }) : assert(
         !(isRequired && isOptional),
         "Both isRequired and isOptional cannot be true",
       );

  @override
  Widget build(BuildContext context) {
    final label = RichText(
      text: TextSpan(
        text: text,
        style: labelStyle ?? context.textTheme.labelLarge,
        children: [
          if (isRequired)
            TextSpan(
              text: ' *',
              style: (labelStyle ?? context.textTheme.labelLarge)?.colour(
                context.colors.error,
              ),
            ),
          if (isOptional)
            TextSpan(
              text: ' (optional)',
              style: (labelStyle ?? context.textTheme.labelLarge)?.colour(
                context.colors.onSurfaceSecondary,
              ),
            ),
        ],
      ),
    );

    final message = tooltip;
    if (message == null) return label;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: label),
        AppSpacing.xs.w,
        Tooltip(
          message: message,
          triggerMode: TooltipTriggerMode.tap,
          constraints: const BoxConstraints(
            maxWidth: AppLayout.tooltipMaxWidth,
          ),
          child: Icon(
            Icons.info_outline_rounded,
            size: AppLayout.iconSm,
            color: context.colors.onSurfaceSecondary,
          ),
        ),
      ],
    );
  }
}
