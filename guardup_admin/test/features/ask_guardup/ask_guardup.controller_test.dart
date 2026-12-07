import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/features/ask_guardup/ask_guardup.dart';
import 'package:guardup_admin/features/ask_guardup/data/models/ask_request.model.dart';
import 'package:guardup_admin/features/ask_guardup/data/models/assistant_block.model.dart';
import 'package:guardup_admin/features/ask_guardup/data/models/assistant_reply.model.dart';
import 'package:guardup_admin/features/ask_guardup/data/repositories/ask_guardup.repository.dart';

class _FakeRepository implements IAskGuardUpRepository {
  final requests = <AskRequest>[];
  var reply = Completer<AssistantReply>();

  @override
  Future<AssistantReply> ask(AskRequest request) {
    requests.add(request);
    return reply.future;
  }

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _FakeRepository();
    container = ProviderContainer.test(
      overrides: [askGuardUpRepositoryProvider.overrideWithValue(repository)],
    );
    container.listen(askGuardUpControllerProvider, (_, _) {});
  });

  Future<void> send(String text) =>
      container.read(askGuardUpControllerProvider.notifier).send(text);

  test('shows a pending reply, then the answer', () async {
    final sending = send('  Hello  ');
    var messages = container.read(askGuardUpControllerProvider);
    expect(messages.first.text, 'Hello');
    expect(messages.last.isStreaming, isTrue);

    repository.reply.complete(const AssistantReply(text: 'Hi'));
    await sending;

    messages = container.read(askGuardUpControllerProvider);
    expect(messages, hasLength(2));
    expect(messages.last.text, 'Hi');
    expect(messages.last.isStreaming, isFalse);
  });

  test('ignores blank questions and questions asked while replying', () async {
    await send('   ');
    final sending = send('First');
    await send('Second');

    repository.reply.complete(const AssistantReply(text: 'ok'));
    await sending;

    expect(repository.requests.map((r) => r.message), ['First']);
  });

  test('marks a failed reply and leaves it out of the history', () async {
    repository.reply.completeError(Exception('offline'));
    await send('First');
    expect(container.read(askGuardUpControllerProvider).last.error, isNotNull);

    repository.reply = Completer()..complete(const AssistantReply(text: 'ok'));
    await send('Second');

    expect(repository.requests.last.history.map((m) => m.text), ['First']);
  });

  test('tells a follow-up which records were on screen', () async {
    repository.reply.complete(
      const AssistantReply(
        text: 'One is waiting.',
        blocks: [
          AssistantBlock.records(
            title: 'Waiting',
            total: 1,
            items: [
              AssistantRecord(
                title: 'Shield Co',
                destination: AssistantDestination(
                  page: AssistantPage.user,
                  id: 'u1',
                ),
              ),
            ],
          ),
        ],
      ),
    );
    await send('Who is waiting?');
    await send('Does this company have ads?');

    final history = repository.requests.last.toJson()['history'] as List;
    expect(
      (history.last as Map)['text'],
      'One is waiting.\nOn screen: Shield Co (user u1)',
    );
  });

  test('a new chat drops the messages and a reply still on its way', () async {
    final sending = send('First');
    container.read(askGuardUpControllerProvider.notifier).clear();

    repository.reply.complete(const AssistantReply(text: 'late'));
    await sending;

    expect(container.read(askGuardUpControllerProvider), isEmpty);
  });

  group('refine', () {
    const preset = AssistantReply(text: 'ready', source: AnswerSource.preset);

    Future<String> askPreset() async {
      repository.reply.complete(preset);
      await send('Overview');
      repository.reply = Completer();
      return container.read(askGuardUpControllerProvider).last.id;
    }

    Future<void> refine(String id) =>
        container.read(askGuardUpControllerProvider.notifier).refine(id);

    test('replaces a preset reply with the Gemini one', () async {
      final id = await askPreset();
      repository.reply.complete(
        const AssistantReply(text: 'better', source: AnswerSource.gemini),
      );
      await refine(id);

      final messages = container.read(askGuardUpControllerProvider);
      expect(messages, hasLength(2));
      expect(messages.last.text, 'better');
      expect(messages.last.source, AnswerSource.gemini);
      expect(repository.requests.last.refine, isTrue);
      expect(repository.requests.last.message, 'Overview');
      expect(repository.requests.last.history, isEmpty);
    });

    test('keeps the preset reply and adds why Gemini failed', () async {
      final id = await askPreset();
      repository.reply.complete(
        const AssistantReply(
          text: 'sorry',
          blocks: [
            AssistantBlock.notice(title: 'Key', description: 'not working'),
          ],
        ),
      );
      await refine(id);

      final message = container.read(askGuardUpControllerProvider).last;
      expect(message.text, 'ready');
      expect(message.source, AnswerSource.preset);
      expect(message.blocks.single, isA<AssistantNoticeBlock>());
      expect(message.isStreaming, isFalse);
    });

    test('keeps the preset reply when the server is unreachable', () async {
      final id = await askPreset();
      repository.reply.completeError(Exception('offline'));
      await refine(id);

      final message = container.read(askGuardUpControllerProvider).last;
      expect(message.text, 'ready');
      expect(message.refineFailed, isTrue);
    });
  });
}
