import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:guardup/core/extensions/number.extension.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_constants.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/shared/widgets/inputs/app_text_field.dart';

/// Message field with attach and send buttons.
class ChatInputBar extends StatefulWidget {
  const ChatInputBar({super.key, required this.onSend, required this.onAttach});

  final ValueChanged<String> onSend;
  final VoidCallback onAttach;

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
      child: AppTextField(
        controller: _controller,
        minLines: 1,
        maxLines: 4,
        textInputAction: TextInputAction.send,
        onFieldSubmitted: (_) => _send(),
        inputFormatters: [
          LengthLimitingTextInputFormatter(AppConstants.chatMessageMaxLength),
        ],
        style: TextStyle(color: context.colors.onSurface),
        decoration: InputDecoration(
          hintText: context.l10n.typeMessageHint,
          fillColor: context.colors.onPrimary,
          enabledBorder: OutlineInputBorder(
            borderRadius: AppRadius.lg.toBorderRadius,
            borderSide: BorderSide(color: context.colors.outlineVariant),
          ),
          prefixIcon: IconButton(
            icon: Icon(
              Icons.add_photo_alternate_outlined,
              color: context.colors.onSurfaceTertiary,
              size: AppSizes.iconMd,
            ),
            onPressed: widget.onAttach,
          ),
          suffixIcon: Padding(
            padding: AppSpacing.xs.allPadding,
            child: QuickContainer(
              w: AppSizes.icon2Xl,
              h: AppSizes.icon2Xl,
              radius: AppRadius.md,
              color: context.colors.primary,
              alignment: Alignment.center,
              onTap: _send,
              child: Icon(
                Icons.send_rounded,
                size: AppSizes.iconLg,
                color: context.colors.onPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
