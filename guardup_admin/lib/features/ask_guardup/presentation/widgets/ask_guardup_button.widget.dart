import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/shared/widgets/buttons/app_icon_button.dart';
import '../screens/ask_guardup.screen.dart';

/// Top-bar entry point to [AskGuardUpScreen].
class AskGuardUpButton extends StatelessWidget {
  const AskGuardUpButton({super.key});

  @override
  Widget build(BuildContext context) {
    final isCurrentRoute =
        GoRouterState.of(context).uri.path == AskGuardUpScreen.route;

    return AppIconButton(
      icon: Icons.auto_awesome_outlined,
      tooltip: context.l10n.askGuardUp,
      isActive: isCurrentRoute,
      foregroundColor: context.colors.onSurfaceSecondary,
      onPressed: () {
        if (!isCurrentRoute) context.go(AskGuardUpScreen.route);
      },
    );
  }
}
