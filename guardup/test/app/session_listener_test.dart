import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/app/session/session_listener.dart';
import 'package:guardup/features/auth/auth.dart';
import 'package:guardup/features/chat/bloc/unread_count/unread_message_count_cubit.dart';
import 'package:guardup/features/notifications/bloc/unread_count/unread_notification_count_cubit.dart';
import 'package:guardup/features/notifications/bloc/user_device/user_device_cubit.dart';
import 'package:guardup/features/notifications/data/models/user_device.model.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthBloc extends MockBloc<AuthEvent, AuthState>
    implements AuthBloc {}

class _MockUnreadCount extends MockCubit<int>
    implements UnreadNotificationCountCubit {}

class _MockUnreadMessages extends MockCubit<int>
    implements UnreadMessageCountCubit {}

class _MockUserDevice extends MockCubit<UserDeviceModel?>
    implements UserDeviceCubit {}

void main() {
  late _MockAuthBloc authBloc;
  late _MockUnreadCount unreadCount;
  late _MockUserDevice userDevice;
  late _MockUnreadMessages unreadMessages;

  const user = UserModel(id: 'u1', name: 'Alex');

  setUp(() {
    authBloc = _MockAuthBloc();
    unreadCount = _MockUnreadCount();
    userDevice = _MockUserDevice();
    unreadMessages = _MockUnreadMessages();
    when(() => unreadMessages.start(any())).thenAnswer((_) async {});
    when(() => unreadMessages.stop()).thenAnswer((_) async {});
    when(() => unreadCount.loadCount(any())).thenAnswer((_) async {});
    when(() => unreadCount.clearAll()).thenReturn(null);
    when(() => userDevice.syncCurrentDevice(userId: any(named: 'userId')))
        .thenAnswer((_) async => null);
    when(() => userDevice.clearCurrentDevice()).thenAnswer((_) async {});
  });

  Future<void> pump(WidgetTester tester) {
    return tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: authBloc),
          BlocProvider<UnreadNotificationCountCubit>.value(value: unreadCount),
          BlocProvider<UserDeviceCubit>.value(value: userDevice),
          BlocProvider<UnreadMessageCountCubit>.value(value: unreadMessages),
        ],
        child: const SessionListener(child: SizedBox.shrink()),
      ),
    );
  }

  testWidgets('sign in loads the unread count and registers the device', (
    tester,
  ) async {
    whenListen(
      authBloc,
      Stream.fromIterable([AuthState.authenticated(user)]),
      initialState: const AuthState.unknown(),
    );

    await pump(tester);
    await tester.pump();

    verify(() => unreadCount.loadCount('u1')).called(1);
    verify(() => userDevice.syncCurrentDevice(userId: 'u1')).called(1);
    verify(() => unreadMessages.start('u1')).called(1);
  });

  testWidgets('sign out clears the unread count and the device token', (
    tester,
  ) async {
    whenListen(
      authBloc,
      Stream.fromIterable([const AuthState.unauthenticated()]),
      initialState: AuthState.authenticated(user),
    );

    await pump(tester);
    await tester.pump();

    // Once on mount for the already-authenticated session, then the sign-out.
    verify(() => unreadCount.loadCount('u1')).called(1);
    verify(() => unreadCount.clearAll()).called(1);
    verify(() => userDevice.clearCurrentDevice()).called(1);
    verify(() => unreadMessages.stop()).called(1);
  });

  testWidgets('does nothing while the session is unknown', (tester) async {
    whenListen(
      authBloc,
      const Stream<AuthState>.empty(),
      initialState: const AuthState.unknown(),
    );

    await pump(tester);

    verifyNever(() => unreadCount.loadCount(any()));
    verifyNever(() => unreadCount.clearAll());
    verifyNever(() => userDevice.clearCurrentDevice());
  });
}
