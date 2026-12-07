import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/shared/widgets/buttons/app_icon_button.dart';
import '/shared/widgets/inputs/app_text_field.dart';

/// Message input with a send button. Enter sends, Shift+Enter adds a line.
class ChatComposer extends StatelessWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.onSend,
  });

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.enter): onSend,
              const SingleActivator(LogicalKeyboardKey.numpadEnter): onSend,
            },
            child: AppTextField(
              controller: controller,
              autofocus: true,
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: context.l10n.askGuardUpInputHint,
              ),
            ),
          ),
        ),
        AppSpacing.sm.w,
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => AppIconButton(
            icon: Icons.arrow_upward_rounded,
            tooltip: context.l10n.askGuardUpSend,
            backgroundColor: colors.primary,
            foregroundColor: colors.onPrimary,
            onPressed: value.text.trim().isEmpty ? null : onSend,
          ),
        ),
      ],
    );
  }
}
