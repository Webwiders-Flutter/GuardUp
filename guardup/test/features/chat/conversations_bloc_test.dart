import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/features/chat/bloc/conversations/conversations_bloc.dart';
import 'package:guardup/features/chat/bloc/unread_count/unread_message_count_cubit.dart';
import 'package:guardup/features/chat/data/models/conversation.model.dart';
import 'package:guardup/features/chat/data/repositories/conversation.repository.dart';
import 'package:guardup/shared/bloc/pagination/paginated_bloc.dart';
import 'package:mocktail/mocktail.dart';

class _MockConversations extends Mock implements ConversationRepository {}

ConversationModel _conversation(String id, int minute) => ConversationModel(
  id: id,
  referenceId: 'booking_$id',
  customerId: 'me',
  providerId: 'peer',
  lastMessageAt: DateTime.utc(2026, 1, 1, 10, minute),
  createdAt: DateTime.utc(2026),
);

void main() {
  late _MockConversations repository;
  late StreamController<String?> changes;

  setUp(() {
    repository = _MockConversations();
    changes = StreamController<String?>();
    when(() => repository.watchChanges()).thenAnswer((_) => changes.stream);
  });

  tearDown(() => changes.close());

  test('a changed conversation moves to the top of the list', () async {
    when(() => repository.getPaginated(page: 1, pageSize: 10)).thenAnswer(
      (_) async =>
          (data: [_conversation('a', 2), _conversation('b', 1)], total: 2),
    );
    when(() => repository.getDetails('b'))
        .thenAnswer((_) async => _conversation('b', 5));
    when(() => repository.getDetails('c'))
        .thenAnswer((_) async => _conversation('c', 9));
    final bloc = ConversationsBloc(repository, pageSize: 10)
      ..add(const PaginationLoadRequested());
    await pumpEventQueue();

    changes.add('b');
    await pumpEventQueue();
    expect(bloc.state.pagination.items.map((c) => c.id), ['b', 'a']);

    changes.add('c');
    await pumpEventQueue();
    expect(bloc.state.pagination.items.map((c) => c.id), ['c', 'b', 'a']);
    expect(bloc.state.pagination.total, 3);

    await bloc.close();
  });

  test('a conversation with no messages left leaves the list', () async {
    when(() => repository.getPaginated(page: 1, pageSize: 10)).thenAnswer(
      (_) async =>
          (data: [_conversation('a', 2), _conversation('b', 1)], total: 2),
    );
    when(() => repository.getDetails('a')).thenAnswer(
      (_) async => _conversation('a', 2).copyWith(lastMessageAt: null),
    );
    final bloc = ConversationsBloc(repository, pageSize: 10)
      ..add(const PaginationLoadRequested());
    await pumpEventQueue();

    changes.add('a');
    await pumpEventQueue();

    expect(bloc.state.pagination.items.map((c) => c.id), ['b']);
    expect(bloc.state.pagination.total, 1);
    await bloc.close();
  });

  test('unread count follows changes and clears on stop', () async {
    var unread = 2;
    when(() => repository.getUnreadCount('me')).thenAnswer((_) async => unread);
    final cubit = UnreadMessageCountCubit(repository);

    await cubit.start('me');
    expect(cubit.state, 2);

    unread = 3;
    changes.add('a');
    await pumpEventQueue();
    expect(cubit.state, 3);

    await cubit.stop();
    expect(cubit.state, 0);
    await cubit.close();
  });
}
