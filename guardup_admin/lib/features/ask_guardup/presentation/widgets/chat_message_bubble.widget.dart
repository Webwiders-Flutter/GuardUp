import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_layout.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/chat_message.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/buttons/app_icon_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '../../data/models/chat_message.model.dart';
import 'assistant_block_card.widget.dart';

/// One chat message: the admin's questions on the right, replies (Markdown)
/// on the left, followed by their cards.
class ChatMessageBubble extends StatelessWidget {
  const ChatMessageBubble({super.key, required this.message, this.onRefine});

  final ChatMessage message;

  /// Redoes a preset reply with Gemini. Null disables the button.
  final VoidCallback? onRefine;

  Future<void> _copy(BuildContext context) async {
    final copied = context.l10n.askGuardUpCopied;
    await Clipboard.setData(ClipboardData(text: message.plainText));
    AppSnackbar.show(message: copied, type: SnackbarType.success);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isUser = message.role.isUser;

    final bubble = QuickContainer(
      px: AppSpacing.lg,
      py: AppSpacing.md,
      radius: AppRadius.lg,
      color: isUser ? colors.primary : colors.surface,
      border: isUser ? null : Border.all(color: colors.borderLight),
      child: _MessageContent(message: message),
    );

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppLayout.chatBubbleMaxWidth,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: isUser
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            bubble,
            // A pending or failed reply has nothing worth copying.
            if (message.error == null && message.text.isNotEmpty) ...[
              AppSpacing.xs.h,
              AppIconButton(
                icon: Icons.copy_rounded,
                tooltip: context.l10n.askGuardUpCopy,
                variant: AppIconButtonVariant.ghost,
                size: AppIconButtonSize.small,
                onPressed: () => _copy(context),
              ),
            ],
            for (final block in message.blocks) ...[
              AppSpacing.sm.h,
              AssistantBlockCard(block: block),
            ],
            if (message.source == AnswerSource.preset) ...[
              AppSpacing.sm.h,
              AppButton(
                text: context.l10n.askGuardUpRefine,
                leading: const Icon(
                  Icons.auto_awesome_outlined,
                  size: AppLayout.iconSm,
                ),
                type: ButtonType.text,
                size: ButtonSize.small,
                fullWidth: false,
                isLoading: message.isStreaming,
                onPressed: onRefine,
              ),
              if (message.refineFailed)
                Text(
                  context.l10n.askGuardUpReplyFailed,
                  style: context.textTheme.bodySmall?.colour(colors.error),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageContent extends StatelessWidget {
  const _MessageContent({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = context.textTheme.bodyMedium;

    if (message.error != null) {
      return Text(
        context.l10n.askGuardUpReplyFailed,
        style: style?.colour(colors.error),
      );
    }

    if (message.isStreaming && message.text.isEmpty) {
      return Text(
        context.l10n.askGuardUpThinking,
        style: style?.colour(colors.onSurfaceSecondary),
      );
    }

    if (message.role.isUser) {
      return SelectableText(
        message.text,
        style: style?.colour(colors.onPrimary),
      );
    }

    return MarkdownBody(data: message.text, selectable: true);
  }
}
