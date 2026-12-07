import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_layout.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '../../di/ask_guardup.providers.dart';
import '../widgets/chat_composer.widget.dart';
import '../widgets/chat_message_bubble.widget.dart';
import '../widgets/chat_welcome.widget.dart';

class AskGuardUpScreen extends ConsumerStatefulWidget {
  static const route = '/ask-guardup';

  const AskGuardUpScreen({super.key});

  @override
  ConsumerState<AskGuardUpScreen> createState() => _AskGuardUpScreenState();
}

class _AskGuardUpScreenState extends ConsumerState<AskGuardUpScreen> {
  final _inputController = TextEditingController();

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  void _send(String prompt) {
    ref.read(askGuardUpControllerProvider.notifier).send(prompt);
  }

  void _sendInput() {
    // Keeps the typed text while the previous reply is still on its way.
    if (ref.read(askGuardUpControllerProvider.notifier).isReplying) return;
    _send(_inputController.text);
    _inputController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(askGuardUpControllerProvider);
    final controller = ref.read(askGuardUpControllerProvider.notifier);
    final isReplying = controller.isReplying;

    return AdminPageBody(
      maxWidth: AppLayout.chatMaxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (messages.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                text: context.l10n.askGuardUpNewChat,
                leading: const Icon(Icons.add_rounded, size: AppLayout.iconSm),
                type: ButtonType.secondaryOff,
                size: ButtonSize.small,
                fullWidth: false,
                onPressed: controller.clear,
              ),
            ),
            AppSpacing.md.h,
          ],
          Expanded(
            child: messages.isEmpty
                ? ChatWelcome(onSuggestionSelected: _send)
                // Reversed so the view stays pinned to the newest message.
                : ListView.separated(
                    reverse: true,
                    itemCount: messages.length,
                    separatorBuilder: (_, _) => AppSpacing.md.h,
                    itemBuilder: (_, index) {
                      final message = messages[messages.length - 1 - index];
                      return ChatMessageBubble(
                        message: message,
                        onRefine: isReplying
                            ? null
                            : () => controller.refine(message.id),
                      );
                    },
                  ),
          ),
          AppSpacing.lg.h,
          ChatComposer(controller: _inputController, onSend: _sendInput),
          AppSpacing.sm.h,
          Text(
            context.l10n.askGuardUpNotSavedNotice,
            textAlign: TextAlign.center,
            style: context.textTheme.labelSmall?.colour(
              context.colors.onSurfaceSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
