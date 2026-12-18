import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/features/admin_access/di/admin_access.providers.dart';
import '/features/auth/di/auth.providers.dart';
import '/shared/widgets/state/app_state_view.dart';

/// Shown instead of the admin panel when the signed-in account may not use it
/// (a customer, a blocked sub-admin) or its permissions could not be loaded.
class NoAccessScreen extends ConsumerWidget {
  const NoAccessScreen({super.key, required this.failedToLoad});

  /// `true` when the session request failed for another reason than access
  /// (offline, server error): the admin can try again.
  final bool failedToLoad;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: failedToLoad
          ? AppStateView.error(
              message: 'Could not load your access',
              subtitle: 'Check your connection and try again.',
              actionText: 'Try again',
              onAction: () =>
                  ref.read(adminSessionControllerProvider.notifier).refresh(),
              secondaryActionText: 'Sign out',
              onSecondaryAction: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
            )
          : AppStateView(
              type: AppViewType.unauthorized,
              message: 'No access to the admin panel',
              subtitle: 'This account cannot use the admin panel. It may be blocked, or it is not an admin account.',
              actionText: 'Sign out',
              onAction: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
            ),
    );
  }
}
