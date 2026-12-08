import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/features/auth/auth.dart';
import '/features/chat/bloc/unread_count/unread_message_count_cubit.dart';
import '/features/notifications/bloc/unread_count/unread_notification_count_cubit.dart';
import '/features/notifications/bloc/user_device/user_device_cubit.dart';

/// Runs the app-wide side effects of the signed-in session:
///
/// - signed in: loads the unread notification and message counts and registers
///   this device's push token for the user;
/// - signed out: clears the unread counts and removes the device token.
///
/// Reacts only when the user or the session status changes, and once on mount
/// for a session that is already known.
class SessionListener extends StatefulWidget {
  const SessionListener({super.key, required this.child});

  final Widget child;

  @override
  State<SessionListener> createState() => _SessionListenerState();
}

class _SessionListenerState extends State<SessionListener> {
  @override
  void initState() {
    super.initState();
    final state = context.read<AuthBloc>().state;
    if (!state.isUnknown) _onSessionChanged(context, state);
  }

  void _onSessionChanged(BuildContext context, AuthState state) {
    final unreadCount = context.read<UnreadNotificationCountCubit>();
    final unreadMessages = context.read<UnreadMessageCountCubit>();
    final userDevice = context.read<UserDeviceCubit>();
    final userId = state.user?.id;

    if (state.isAuthenticated && userId != null && userId.isNotEmpty) {
      unawaited(unreadCount.loadCount(userId));
      unawaited(unreadMessages.start(userId));
      unawaited(userDevice.syncCurrentDevice(userId: userId));
    } else if (state.isUnauthenticated) {
      unreadCount.clearAll();
      unawaited(unreadMessages.stop());
      unawaited(userDevice.clearCurrentDevice());
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (p, c) =>
          p.user?.id != c.user?.id || p.sessionStatus != c.sessionStatus,
      listener: _onSessionChanged,
      child: widget.child,
    );
  }
}
