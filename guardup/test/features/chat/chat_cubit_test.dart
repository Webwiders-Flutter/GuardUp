import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/features/chat/bloc/chat/chat_cubit.dart';
import 'package:guardup/features/chat/data/active_chats.dart';
import 'package:guardup/features/chat/data/enums/message_type.enum.dart';
import 'package:guardup/features/chat/data/models/chat_args.model.dart';
import 'package:guardup/features/chat/data/models/conversation.model.dart';
import 'package:guardup/features/chat/data/models/message.model.dart';
import 'package:guardup/features/chat/data/models/send_message_request.model.dart';
import 'package:guardup/features/chat/data/repositories/conversation.repository.dart';
import 'package:guardup/features/chat/data/repositories/message.repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockConversations extends Mock implements ConversationRepository {}

class _MockMessages extends Mock implements MessageRepository {}

ConversationModel _conversation({bool isReadOnly = false}) => ConversationModel(
  id: 'c1',
  referenceId: 'b1',
  customerId: 'me',
  providerId: 'peer',
  createdAt: DateTime.utc(2026),
  isReadOnly: isReadOnly,
);

MessageModel _message(String id, int minute, {String sender = 'peer'}) =>
    MessageModel(
      id: id,
      conversationId: 'c1',
      senderId: sender,
      message: id,
      createdAt: DateTime.utc(2026, 1, 1, 10, minute),
    );

void main() {
  late _MockConversations conversations;
  late _MockMessages messages;
  late StreamController<MessageModel?> incoming;
  late StreamController<String> deleted;
  late ChatCubit cubit;

  setUpAll(() {
    registerFallbackValue(XFile(''));
    registerFallbackValue(_message('', 0));
    registerFallbackValue(
      const SendMessageRequest(id: '', conversationId: '', senderId: ''),
    );
  });

  setUp(() {
    conversations = _MockConversations();
    messages = _MockMessages();
    incoming = StreamController<MessageModel?>.broadcast();
    cubit = ChatCubit(
      conversations: conversations,
      messages: messages,
      userId: 'me',
      newId: () => 'new',
      pageSize: 2,
    );

    when(() => conversations.getDetails('c1'))
        .thenAnswer((_) async => _conversation());
    when(() => conversations.markRead(any())).thenAnswer((_) async {});
    when(() => conversations.watchChanges(conversationId: 'c1'))
        .thenAnswer((_) => const Stream.empty());
    when(() => conversations.watchBooking('b1'))
        .thenAnswer((_) => const Stream.empty());
    when(() => messages.watch('c1')).thenAnswer((_) => incoming.stream);
    deleted = StreamController<String>.broadcast();
    when(() => messages.watchDeleted()).thenAnswer((_) => deleted.stream);
    when(() => messages.getHistory(conversationId: 'c1', pageSize: 2))
        .thenAnswer(
          (_) async =>
              (data: [_message('m2', 2), _message('m1', 1)], hasMore: true),
        );
  });

  tearDown(() async {
    await cubit.close();
    await incoming.close();
    await deleted.close();
  });

  Future<void> open() => cubit.open(const ChatArgs.conversation('c1'));

  List<String> ids() => cubit.state.messages.map((m) => m.id).toList();

  test('open loads the newest messages and marks them read', () async {
    await open();

    expect(ids(), ['m2', 'm1']);
    expect(cubit.state.hasMore, isTrue);
    expect(cubit.state.canSend, isTrue);
    verify(() => conversations.markRead('c1')).called(1);
  });

  test('open reports a failure', () async {
    when(() => conversations.getDetails('c1')).thenThrow(ApiException('nope'));

    await open();

    expect(cubit.state.conversation.errorMessageOrNull, 'nope');
    expect(cubit.state.canSend, isFalse);
  });

  test('loadOlder appends messages older than the oldest one', () async {
    when(
      () => messages.getHistory(
        conversationId: 'c1',
        pageSize: 2,
        before: _message('m1', 1).createdAt,
      ),
    ).thenAnswer((_) async => (data: [_message('m0', 0)], hasMore: false));
    await open();

    await cubit.loadOlder();

    expect(ids(), ['m2', 'm1', 'm0']);
    expect(cubit.state.hasMore, isFalse);
  });

  test('send shows the message once, also after its realtime echo', () async {
    final saved = _message('new', 3, sender: 'me');
    when(() => messages.send(any())).thenAnswer((_) async => saved);
    await open();

    await cubit.send('  hello ');
    incoming.add(saved);
    await pumpEventQueue();

    expect(ids(), ['new', 'm2', 'm1']);
    expect(cubit.state.sendingIds, isEmpty);
  });

  test('a failed send can be retried', () async {
    when(() => messages.send(any())).thenThrow(ApiException('offline'));
    await open();

    await cubit.send('hello');
    expect(cubit.state.failedIds, {'new'});
    expect(cubit.state.sendStatus.errorMessageOrNull, 'offline');

    when(() => messages.send(any()))
        .thenAnswer((_) async => _message('new', 3, sender: 'me'));
    await cubit.retry('new');

    expect(cubit.state.failedIds, isEmpty);
    expect(ids(), ['new', 'm2', 'm1']);
  });

  test(
    'nothing is sent while the chat is read-only or text is blank',
    () async {
      await open();
      await cubit.send('   ');
      when(() => conversations.getDetails('c1'))
          .thenAnswer((_) async => _conversation(isReadOnly: true));
      await cubit.close();
      cubit = ChatCubit(
        conversations: conversations,
        messages: messages,
        userId: 'me',
        pageSize: 2,
      );
      await incoming.close();
      incoming = StreamController<MessageModel?>.broadcast();
      await open();

      await cubit.send('hello');

      verifyNever(() => messages.send(any()));
    },
  );

  test('an image is uploaded before its message is saved', () async {
    final calls = <String>[];
    when(
      () => messages.uploadAttachment(
        path: any(named: 'path'),
        file: any(named: 'file'),
      ),
    ).thenAnswer((i) async => calls.add('upload ${i.namedArguments[#path]}'));
    when(() => messages.send(any())).thenAnswer((_) async {
      calls.add('send');
      return _message('new', 3, sender: 'me');
    });
    await open();

    await cubit.sendImage(XFile('/tmp/photo.png'));

    expect(calls, ['upload c1/new.png', 'send']);
    expect(cubit.state.localAttachments.keys, ['new']);
    expect(cubit.state.sendingIds, isEmpty);
  });

  test('a document keeps its name and is sent as a file', () async {
    when(
      () => messages.uploadAttachment(
        path: any(named: 'path'),
        file: any(named: 'file'),
      ),
    ).thenAnswer((_) async {});
    when(() => messages.send(any())).thenAnswer((_) async {
      return _message('new', 3, sender: 'me');
    });
    await open();

    await cubit.sendAttachment(XFile('/tmp/Contract v2.PDF'));

    verify(
      () => messages.uploadAttachment(
        path: 'c1/new.pdf',
        file: any(named: 'file'),
      ),
    ).called(1);
    final request =
        verify(() => messages.send(captureAny())).captured.single
            as SendMessageRequest;
    expect(request.messageType, MessageType.file);
    expect(request.attachmentName, 'Contract v2.PDF');
  });

  test('a shared place is sent with its point and address', () async {
    when(() => messages.send(any())).thenAnswer((_) async {
      return _message('new', 3, sender: 'me');
    });
    await open();

    await cubit.sendLocation(
      latitude: 28.6139,
      longitude: 77.209,
      address: ' India Gate, New Delhi ',
    );

    final request =
        verify(() => messages.send(captureAny())).captured.single
            as SendMessageRequest;
    expect(request.messageType, MessageType.location);
    expect(request.latitude, 28.6139);
    expect(request.longitude, 77.209);
    expect(request.message, 'India Gate, New Delhi');
    expect(request.toJson()['latitude'], 28.6139);
  });

  test('a failed upload saves no message and can be retried', () async {
    when(
      () => messages.uploadAttachment(
        path: any(named: 'path'),
        file: any(named: 'file'),
      ),
    ).thenThrow(ApiException('offline'));
    await open();

    await cubit.sendImage(XFile('/tmp/photo.jpg'));

    verifyNever(() => messages.send(any()));
    expect(cubit.state.failedIds, {'new'});
  });

  test('a received image gets a temporary link', () async {
    when(() => messages.getAttachmentUrl('c1/m3.jpg'))
        .thenAnswer((_) async => 'https://signed');
    await open();

    incoming.add(
      _message('m3', 3).copyWith(attachmentUrl: 'c1/m3.jpg', message: null),
    );
    await pumpEventQueue();

    expect(cubit.state.attachmentUrls, {'c1/m3.jpg': 'https://signed'});
  });

  test('the chat counts as on screen until it is closed', () async {
    await open();
    expect(ActiveChats.contains('c1'), isTrue);

    await cubit.close();
    expect(ActiveChats.contains('c1'), isFalse);
  });

  test('an incoming message is added and marked read', () async {
    await open();
    clearInteractions(conversations);

    incoming.add(_message('m3', 3));
    await pumpEventQueue();

    expect(ids(), ['m3', 'm2', 'm1']);
    verify(() => conversations.markRead('c1')).called(1);
  });

  void historyWithOwnMessage({bool hasMore = false}) {
    when(() => messages.getHistory(conversationId: 'c1', pageSize: 2))
        .thenAnswer(
          (_) async => (
            data: [
              _message('mine', 2, sender: 'me'),
              _message('m1', 1),
            ],
            hasMore: hasMore,
          ),
        );
  }

  test('delete shows progress, then removes the message', () async {
    historyWithOwnMessage();
    final response = Completer<void>();
    when(() => messages.deleteMessage(any()))
        .thenAnswer((_) => response.future);
    await open();

    final deleting = cubit.delete('mine');
    expect(cubit.state.deletingIds, {'mine'});
    expect(cubit.state.deleteStatus.isLoading, isTrue);
    await cubit.delete('mine'); // A second tap does nothing.
    response.complete();
    await deleting;
    incoming.add(_message('mine', 2, sender: 'me')); // A late echo.
    await pumpEventQueue();

    expect(ids(), ['m1']);
    expect(cubit.state.deletingIds, isEmpty);
    expect(cubit.state.deleteStatus.isSuccess, isTrue);
    verify(() => messages.deleteMessage(any())).called(1);
  });

  test('a failed delete keeps the message', () async {
    historyWithOwnMessage();
    when(() => messages.deleteMessage(any()))
        .thenThrow(ApiException('offline'));
    await open();

    await cubit.delete('mine');

    expect(ids(), ['mine', 'm1']);
    expect(cubit.state.deletingIds, isEmpty);
    expect(cubit.state.deleteStatus.errorMessageOrNull, 'offline');
  });

  test("the other party's message cannot be deleted", () async {
    await open();

    await cubit.delete('m1');

    verifyNever(() => messages.deleteMessage(any()));
  });

  test('a message deleted by the other party disappears', () async {
    await open();

    deleted.add('m2');
    await pumpEventQueue();

    expect(ids(), ['m1']);
  });

  test('a reconnect drops messages deleted while offline', () async {
    await open();
    when(() => messages.getHistory(conversationId: 'c1', pageSize: 2))
        .thenAnswer((_) async => (data: [_message('m1', 1)], hasMore: false));

    incoming.add(null);
    await pumpEventQueue();

    expect(ids(), ['m1']);
  });
}
