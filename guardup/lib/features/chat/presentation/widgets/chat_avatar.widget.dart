import 'package:flutter/material.dart';
import 'package:guardup/core/extensions/number.extension.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/extensions/context.extension.dart';
import '/shared/widgets/sections/app_image.dart';

/// Round photo of a chat party, with a person icon when there is none.
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({super.key, required this.imageUrl, required this.size});

  final String? imageUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final placeholder = QuickContainer(
      w: size,
      h: size,
      shape: .circle,
      color: context.colors.surfaceContainerHigh,
      alignment: Alignment.center,
      child: Icon(
        Icons.person_rounded,
        size: size / 2,
        color: context.colors.onSurfaceVariant,
      ),
    );
    final url = imageUrl;
    if (url == null || url.isEmpty) return placeholder;

    return AppImage.network(
      imageUrl: url,
      width: size,
      height: size,
      borderRadius: AppRadius.full.toBorderRadius,
      errorWidget: placeholder,
    );
  }
}
