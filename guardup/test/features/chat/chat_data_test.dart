import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/extensions/booking.extension.dart';
import 'package:guardup/core/extensions/conversation.extension.dart';
import 'package:guardup/features/body_guard/data/models/body_guard.model.dart';
import 'package:guardup/features/booking/data/models/booking.model.dart';
import 'package:guardup/features/chat/data/enums/conversation_reference_type.enum.dart';
import 'package:guardup/features/chat/data/models/conversation.model.dart';
import 'package:guardup/features/chat/data/models/create_conversation_request.model.dart';
import 'package:guardup/features/chat/data/models/message.model.dart';
import 'package:guardup/features/chat/data/repositories/conversation.repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _request = CreateConversationRequest(
  referenceType: ConversationReferenceType.booking,
  referenceId: 'b1',
  customerId: 'cust',
  providerId: 'prov',
);

final _row = <String, dynamic>{
  'id': 'c1',
  'reference_type': 'BOOKING',
  'reference_id': 'b1',
  'customer_id': 'cust',
  'provider_id': 'prov',
  'created_at': '2026-01-01T10:00:00Z',
};

/// A repository whose requests are answered by [respond].
ConversationRepository _repository(
  http.Response Function(http.Request) respond,
) => ConversationRepository(
  SupabaseClient(
    'http://localhost',
    'key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient((request) async => respond(request)),
  ),
);

http.Response _json(http.Request request, Object body, [int status = 200]) =>
    http.Response(
      jsonEncode(body),
      status,
      request: request,
      headers: {'content-type': 'application/json'},
    );

void main() {
  group('getOrCreate', () {
    test('returns the existing conversation without inserting', () async {
      final methods = <String>[];
      final repository = _repository((request) {
        methods.add(request.method);
        return _json(request, [_row]);
      });

      expect((await repository.getOrCreate(_request)).id, 'c1');
      expect(methods, ['GET']);
    });

    test('reads the row again when the other side created it', () async {
      final methods = <String>[];
      final repository = _repository((request) {
        methods.add(request.method);
        if (request.method == 'POST') {
          return _json(request, {'code': '23505', 'message': 'duplicate'}, 409);
        }
        return _json(request, methods.length == 1 ? [] : [_row]);
      });

      expect((await repository.getOrCreate(_request)).id, 'c1');
      expect(methods, ['GET', 'POST', 'GET']);
    });

    test('passes a refused insert on', () async {
      final repository = _repository(
        (request) => request.method == 'POST'
            ? _json(request, {'code': '42501', 'message': 'denied'}, 403)
            : _json(request, []),
      );

      expect(
        repository.getOrCreate(_request),
        throwsA(isA<PostgrestException>()),
      );
    });
  });

  test('a conversation without computed fields is read-only', () {
    expect(ConversationModel.fromJson(_row).isReadOnly, isTrue);
  });

  test('a message is read once the other side opened the chat after it', () {
    final conversation = ConversationModel.fromJson({
      ..._row,
      'provider_last_read_at': '2026-01-01T10:05:00Z',
    });
    MessageModel at(int minute) => MessageModel(
      id: '$minute',
      conversationId: 'c1',
      senderId: 'cust',
      createdAt: DateTime.utc(2026, 1, 1, 10, minute),
    );

    expect(conversation.isReadByPeer(at(4), 'cust'), isTrue);
    expect(conversation.isReadByPeer(at(6), 'cust'), isFalse);
  });

  test('a solo guard booking opens a chat with the guard account', () {
    final booking = BookingModel(
      id: 'b1',
      bookingNumber: 'BK-1',
      customerId: 'cust',
      createdAt: DateTime.utc(2026),
      bodyguards: const [BodyGuardModel(id: 'g1', userId: 'prov')],
    );

    expect(booking.conversationRequest, _request);
    expect(booking.copyWith(bodyguards: null).conversationRequest, isNull);
    expect(booking.copyWith(companyId: 'co').conversationRequest, isNull);
  });
}
