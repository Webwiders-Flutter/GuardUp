import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/error/api_exception.dart';
import '/core/repositories/base.repository.dart';
import '/core/repositories/realtime_changes.dart';
import '../enums/conversation_reference_type.enum.dart';
import '../models/conversation.model.dart';
import '../models/create_conversation_request.model.dart';

/// Repository for `public.conversations`. Row level security limits every read
/// to the caller's own conversations.
class ConversationRepository extends BaseSupabaseRepository<ConversationModel> {
  ConversationRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.conversations,
        fromJson: ConversationModel.fromJson,
        entityName: 'conversation',
        searchFields: const [JsonKeys.peerName],
        selectColumns: _selectColumns,
        primarySortColumn: JsonKeys.lastMessageAt,
        primarySortAscending: false,
      );

  static const String _selectColumns =
      '''
    *,
    ${JsonKeys.peerName},
    ${JsonKeys.peerImageUrl},
    ${JsonKeys.isReadOnly},
    ${JsonKeys.booking}(*, ${JsonKeys.isCompleted})
  ''';

  /// PostgREST error code for a unique constraint violation.
  static const String _uniqueViolation = '23505';

  /// One page of conversations that have at least one message, newest first.
  @override
  Future<({List<ConversationModel> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    bool? isActive,
    String? search,
    String? selectColumnsOverride,
    CustomQueryBuilder? customQuery,
  }) {
    return super.getPaginated(
      page: page,
      pageSize: pageSize,
      isActive: isActive,
      search: search,
      selectColumnsOverride: selectColumnsOverride,
      customQuery: (query) {
        final withMessages = query.not(JsonKeys.lastMessageAt, 'is', null);
        return customQuery?.call(withMessages) ?? withMessages;
      },
    );
  }

  /// The conversation of a reference, or `null` when there is none yet.
  Future<ConversationModel?> findByReference(
    ConversationReferenceType type,
    String referenceId,
  ) async {
    final row = await client
        .from(tableName)
        .select(_selectColumns)
        .eq(JsonKeys.referenceType, type.apiValue)
        .eq(JsonKeys.referenceId, referenceId)
        .maybeSingle();
    return row == null ? null : fromJson(row);
  }

  /// Returns the reference's conversation, creating it on first use.
  Future<ConversationModel> getOrCreate(
    CreateConversationRequest request,
  ) async {
    final existing = await findByReference(
      request.referenceType,
      request.referenceId,
    );
    if (existing != null) return existing;

    try {
      await client.from(tableName).insert(request.toJson());
    } on PostgrestException catch (e) {
      // The other party created it in the meantime.
      if (e.code != _uniqueViolation) rethrow;
    }

    // Read it separately: the computed fields cannot see a row from inside the
    // statement that inserts it.
    final created = await findByReference(
      request.referenceType,
      request.referenceId,
    );
    if (created == null) {
      throw ApiException('Unable to open the chat. Please try again later.');
    }
    return created;
  }

  /// Marks the conversation read for the signed-in side.
  Future<void> markRead(String conversationId) async {
    await client.rpc(
      DatabaseFunctions.markConversationRead,
      params: {'p_conversation_id': conversationId},
    );
  }

  /// Unread messages of [userId] across all conversations.
  Future<int> getUnreadCount(String userId) async {
    final rows = await client
        .from(tableName)
        .select(
          '${JsonKeys.customerId}, ${JsonKeys.customerUnreadCount}, '
          '${JsonKeys.providerUnreadCount}',
        )
        .or(
          '${JsonKeys.customerUnreadCount}.gt.0,'
          '${JsonKeys.providerUnreadCount}.gt.0',
        );

    return rows.fold<int>(0, (total, row) {
      final column = row[JsonKeys.customerId] == userId
          ? JsonKeys.customerUnreadCount
          : JsonKeys.providerUnreadCount;
      return total + (row[column] as num).toInt();
    });
  }

  /// Ids of conversations that changed; `null` after a (re)connect.
  Stream<String?> watchChanges({String? conversationId}) => watchRowChanges(
    client,
    table: tableName,
    filterColumn: conversationId == null ? null : JsonKeys.id,
    filterValue: conversationId,
  ).map((row) => row?[JsonKeys.id] as String?);

  /// Fires when the booking behind a conversation changes, which can open or
  /// close its chat.
  Stream<void> watchBooking(String bookingId) => watchRowChanges(
    client,
    table: DatabaseTables.bookings,
    filterColumn: JsonKeys.id,
    filterValue: bookingId,
  );
}
