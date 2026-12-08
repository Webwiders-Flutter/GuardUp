import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/core/di/injection_container.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/features/reports/bloc/report_user/report_user_cubit.dart';
import 'package:guardup/features/reports/data/repositories/user_report.repository.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/blocking/bloc/user_block/user_block_cubit.dart';
import 'package:guardup/features/blocking/data/models/user_block.model.dart';
import 'package:guardup/features/booking/data/models/booking.model.dart';
import 'package:guardup/features/chat/bloc/chat/chat_cubit.dart';
import 'package:guardup/features/chat/data/models/chat_args.model.dart';
import 'package:guardup/features/chat/data/models/conversation.model.dart';
import 'package:guardup/features/chat/data/models/message.model.dart';
import 'package:guardup/features/chat/presentation/screens/chat.screen.dart';
import 'package:guardup/features/chat/presentation/widgets/chat_input_bar.widget.dart';
import 'package:guardup/features/chat/presentation/widgets/conversation_card.widget.dart';
import 'package:guardup/gen/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _MockReports extends Mock implements UserReportRepository {}

class _MockBlockCubit extends MockCubit<UserBlockState>
    implements UserBlockCubit {}

class _MockChatCubit extends MockCubit<ChatState> implements ChatCubit {}

ConversationModel _conversation({bool isReadOnly = false}) => ConversationModel(
  id: 'c1',
  referenceId: 'b1',
  customerId: 'me',
  providerId: 'peer',
  peerName: 'Vikram Singh',
  isReadOnly: isReadOnly,
  lastMessage: 'On my way',
  lastMessageSenderId: 'peer',
  lastMessageAt: DateTime.now(),
  customerUnreadCount: 3,
  createdAt: DateTime.utc(2026),
  booking: BookingModel(
    id: 'b1',
    bookingNumber: 'BK-1234',
    customerId: 'me',
    createdAt: DateTime.utc(2026),
  ),
);

MessageModel _message(String id, String sender) => MessageModel(
  id: id,
  conversationId: 'c1',
  senderId: sender,
  message: 'text $id',
  createdAt: DateTime.now(),
);

void main() {
  late _MockChatCubit cubit;
  late _MockBlockCubit blockCubit;

  setUp(() {
    cubit = _MockChatCubit();
    blockCubit = _MockBlockCubit();
    when(() => blockCubit.state).thenReturn(const UserBlockState(userId: 'me'));
    when(() => cubit.send(any())).thenAnswer((_) async {});
    when(() => cubit.retry(any())).thenAnswer((_) async {});
    when(() => cubit.loadOlder()).thenAnswer((_) async {});
    when(() => cubit.delete(any())).thenAnswer((_) async {});
    when(() => cubit.isClosed).thenReturn(false);
  });

  Widget chatView() => MultiBlocProvider(
    providers: [
      BlocProvider<ChatCubit>.value(value: cubit),
      BlocProvider<UserBlockCubit>.value(value: blockCubit),
    ],
    child: const ChatView(args: ChatArgs.conversation('c1'), userId: 'me'),
  );

  Widget app(Widget child) => MaterialApp(
    theme: AppTheme.lightTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );

  Future<void> pumpChat(WidgetTester tester, ChatState state) async {
    // A phone: the default test window is as wide as a tablet.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    when(() => cubit.state).thenReturn(state);
    await tester.pumpWidget(app(chatView()));
    await tester.pump();
  }

  ChatState loaded({bool isReadOnly = false, Set<String> failed = const {}}) =>
      ChatState(
        conversation: ApiState.success(_conversation(isReadOnly: isReadOnly)),
        history: const ApiState.success(null),
        messages: [_message('2', 'me'), _message('1', 'peer')],
        failedIds: failed,
      );

  testWidgets('shows the messages and sends what is typed', (tester) async {
    await pumpChat(tester, loaded());

    expect(find.text('Vikram Singh'), findsOneWidget);
    expect(find.text('BK-1234'), findsOneWidget);
    expect(find.text('text 1'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);

    await tester.enterText(find.byType(TextField), ' hello ');
    await tester.tap(find.byIcon(Icons.send_rounded));

    verify(() => cubit.send('hello')).called(1);
  });

  testWidgets('a read-only chat has no input', (tester) async {
    await pumpChat(tester, loaded(isReadOnly: true));

    expect(find.byType(ChatInputBar), findsNothing);
    expect(find.textContaining('read-only'), findsOneWidget);
  });

  testWidgets('tapping a failed message retries it', (tester) async {
    await pumpChat(tester, loaded(failed: {'2'}));

    await tester.tap(find.text('Not sent. Tap to retry.'));

    verify(() => cubit.retry('2')).called(1);
  });

  testWidgets('a refused chat explains that it is closed', (tester) async {
    await pumpChat(
      tester,
      ChatState(
        conversation: ApiState.failure(
          'denied',
          error: ApiException('denied', type: ApiErrorType.forbidden),
        ),
      ),
    );

    expect(
      find.text('Chat is not available for this booking.'),
      findsOneWidget,
    );
  });

  testWidgets('the list card shows the name, preview and unread count', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        Scaffold(
          body: ConversationCard(conversation: _conversation(), userId: 'me'),
        ),
      ),
    );

    expect(find.text('Vikram Singh'), findsOneWidget);
    expect(find.text('On my way'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('long press on an own message offers delete', (tester) async {
    await pumpChat(tester, loaded());

    await tester.longPress(find.text('text 1'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Delete'), findsNothing);

    await tester.longPress(find.text('text 2'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('delete asks for confirmation first', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    when(() => cubit.state).thenReturn(loaded());
    // The popup closes itself through GoRouter.
    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: GoRouter(
          routes: [GoRoute(path: '/', builder: (_, _) => chatView())],
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    await tester.longPress(find.text('text 2'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Delete'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Delete message'), findsOneWidget);
    verifyNever(() => cubit.delete(any()));

    await tester.tap(find.text('Delete').last);
    await tester.pump(const Duration(seconds: 1));

    verify(() => cubit.delete('2')).called(1);
  });

  testWidgets('a read-only chat offers no delete', (tester) async {
    await pumpChat(tester, loaded(isReadOnly: true));

    await tester.longPress(find.text('text 2'));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('the header menu opens the report form', (tester) async {
    sl.registerFactory<ReportUserCubit>(() => ReportUserCubit(_MockReports()));
    addTearDown(sl.reset);
    await pumpChat(tester, loaded(isReadOnly: true));

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Report'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Report Vikram Singh'), findsOneWidget);
    expect(find.text('Submit report'), findsOneWidget);
  });

  testWidgets('a block replaces the input with a notice, both ways', (
    tester,
  ) async {
    UserBlockState blocked(String by, String of) => UserBlockState(
      userId: 'me',
      blocks: ApiState.success([
        UserBlockModel(id: 'x', blockerId: by, blockedId: of),
      ]),
    );

    when(() => blockCubit.state).thenReturn(blocked('me', 'peer'));
    await pumpChat(tester, loaded());
    expect(find.byType(ChatInputBar), findsNothing);
    expect(find.textContaining('You blocked Vikram Singh'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Unblock'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    when(() => blockCubit.state).thenReturn(blocked('peer', 'me'));
    await pumpChat(tester, loaded());
    expect(find.byType(ChatInputBar), findsNothing);
    expect(find.textContaining('Vikram Singh has blocked you'), findsOneWidget);
  });

  testWidgets('blocking first lists the pending bookings', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    when(() => cubit.state).thenReturn(loaded());
    when(() => blockCubit.state).thenReturn(
      const UserBlockState(userId: 'me', blocks: ApiState.success([])),
    );
    when(() => blockCubit.isClosed).thenReturn(false);
    when(() => blockCubit.block()).thenAnswer((_) async {});
    when(() => blockCubit.getPendingBookings()).thenAnswer(
      (_) async => [
        BookingModel(
          id: 'b2',
          bookingNumber: 'BK-PENDING',
          customerId: 'me',
          createdAt: DateTime.utc(2026),
        ),
      ],
    );
    // The popup closes itself through GoRouter.
    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: GoRouter(
          routes: [GoRoute(path: '/', builder: (_, _) => chatView())],
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Block'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('BK-PENDING'), findsOneWidget);
    expect(find.textContaining('will reject'), findsOneWidget);
    verifyNever(() => blockCubit.block());

    await tester.tap(find.text('Confirm'));
    await tester.pump(const Duration(seconds: 1));

    verify(() => blockCubit.block()).called(1);
  });
}
