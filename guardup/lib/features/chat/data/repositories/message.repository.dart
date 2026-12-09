import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/constants/api/storage_buckets.dart';
import '/core/constants/app_constants.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/file_object.extension.dart';
import '/core/logger/app_logger.dart';
import '/core/repositories/base.repository.dart';
import '/core/repositories/realtime_changes.dart';
import '/core/services/file_storage/file_storage.service.dart';
import '/core/services/file_storage/models/file_upload_request.model.dart';
import '../models/message.model.dart';
import '../models/send_message_request.model.dart';

/// Repository for `public.messages` and the images and files they point at.
class MessageRepository extends BaseSupabaseRepository<MessageModel> {
  MessageRepository(SupabaseClient client, this._storage)
    : super(
        client: client,
        tableName: DatabaseTables.messages,
        fromJson: MessageModel.fromJson,
        entityName: 'message',
        searchFields: const [JsonKeys.message],
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  final FileStorageService _storage;

  /// PostgREST error code for a unique constraint violation.
  static const String _uniqueViolation = '23505';

  /// Up to [pageSize] messages older than [before] (the newest ones when
  /// `null`), newest first. A time cursor, unlike a page number, is not shifted
  /// by messages that arrive meanwhile.
  Future<({List<MessageModel> data, bool hasMore})> getHistory({
    required String conversationId,
    required int pageSize,
    DateTime? before,
  }) async {
    final result = await getPaginated(
      page: 1,
      pageSize: pageSize,
      customQuery: (query) {
        var scoped = query.eq(JsonKeys.conversationId, conversationId);
        if (before != null) {
          scoped = scoped.lt(
            JsonKeys.createdAt,
            before.toUtc().toIso8601String(),
          );
        }
        return scoped;
      },
    );
    return (data: result.data, hasMore: result.total > result.data.length);
  }

  /// Saves a message. Safe to repeat with the same request.
  Future<MessageModel> send(SendMessageRequest request) async {
    try {
      final row = await client
          .from(tableName)
          .insert(request.toJson())
          .select()
          .single();
      return fromJson(row);
    } on PostgrestException catch (e) {
      // An earlier attempt was saved although its response was lost.
      if (e.code != _uniqueViolation) rethrow;
      return getDetails(request.id);
    }
  }

  /// Permanently deletes the caller's own [message] and its image. Safe to
  /// repeat, and fine for a message that was never saved.
  Future<void> deleteMessage(MessageModel message) async {
    final deleted = await client
        .from(tableName)
        .delete()
        .eq(JsonKeys.id, message.id)
        .select(JsonKeys.id);
    if (deleted.isEmpty) {
      // Row level security refuses by deleting nothing, without an error.
      final remaining = await client
          .from(tableName)
          .select(JsonKeys.id)
          .eq(JsonKeys.id, message.id)
          .maybeSingle();
      if (remaining != null) {
        throw ApiException(
          'This message can no longer be deleted.',
          type: ApiErrorType.forbidden,
        );
      }
    }

    final path = message.attachmentUrl;
    if (path == null) return;
    try {
      await _storage.deleteSingleFile(bucket: StorageBuckets.chat, path: path);
    } on Exception catch (e) {
      // The message is gone; a leftover file must not report a failure.
      AppLogger.w(
        'Failed to delete a chat image: $e',
        tag: 'MessageRepository',
      );
    }
  }

  /// Uploads a chat image or file to [path]. Safe to repeat for the same path.
  Future<void> uploadAttachment({
    required String path,
    required XFile file,
  }) async {
    try {
      await _storage.uploadSingleFile(
        FileUploadRequest.fromXFile(
          bucket: StorageBuckets.chat,
          path: path,
          xFile: file,
          contentType: path.resolvedMimeType,
        ),
      );
    } on StorageException catch (e) {
      // An earlier attempt uploaded it but the message was not saved.
      if (e.statusCode != '409') rethrow;
    }
  }

  /// A temporary link to a private chat image or file.
  Future<String> getAttachmentUrl(String path) => _storage.createSignedUrl(
    bucket: StorageBuckets.chat,
    path: path,
    expiresIn: AppConstants.chatImageLinkLifetime.inSeconds,
  );

  /// Ids of deleted messages, of any conversation.
  Stream<String> watchDeleted() =>
      watchRowDeletes(client, table: tableName, column: JsonKeys.id);

  /// New messages of a conversation; `null` after a (re)connect.
  Stream<MessageModel?> watch(String conversationId) => watchRowChanges(
    client,
    table: tableName,
    filterColumn: JsonKeys.conversationId,
    filterValue: conversationId,
  ).map((row) => row == null ? null : fromJson(row));
}
