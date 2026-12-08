import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/constants/api/storage_buckets.dart';
import '/core/constants/app_constants.dart';
import '/core/repositories/base.repository.dart';
import '/core/repositories/realtime_changes.dart';
import '/core/services/file_storage/file_storage.service.dart';
import '/core/services/file_storage/models/file_upload_request.model.dart';
import '../models/message.model.dart';
import '../models/send_message_request.model.dart';

/// Repository for `public.messages` and the images they point at.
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

  /// Uploads a chat image to [path]. Safe to repeat for the same path.
  Future<void> uploadImage({required String path, required XFile file}) async {
    final extension = path.split('.').last;
    try {
      await _storage.uploadSingleFile(
        FileUploadRequest.fromXFile(
          bucket: StorageBuckets.chat,
          path: path,
          xFile: file,
          contentType: 'image/${extension == 'jpg' ? 'jpeg' : extension}',
        ),
      );
    } on StorageException catch (e) {
      // An earlier attempt uploaded it but the message was not saved.
      if (e.statusCode != '409') rethrow;
    }
  }

  /// A temporary link to a private chat image.
  Future<String> getImageUrl(String path) => _storage.createSignedUrl(
    bucket: StorageBuckets.chat,
    path: path,
    expiresIn: AppConstants.chatImageLinkLifetime.inSeconds,
  );

  /// New messages of a conversation; `null` after a (re)connect.
  Stream<MessageModel?> watch(String conversationId) => watchRowChanges(
    client,
    table: tableName,
    filterColumn: JsonKeys.conversationId,
    filterValue: conversationId,
  ).map((row) => row == null ? null : fromJson(row));
}
