import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/repositories/realtime_changes.dart';
import '../models/blocked_user.model.dart';
import '../models/user_block.model.dart';

/// Repository for `public.user_blocks`. [userId] is always the signed-in user;
/// row level security shows only the blocks that involve them.
class UserBlockRepository {
  UserBlockRepository(this._client);

  final SupabaseClient _client;
  final _changes = StreamController<void>.broadcast();

  /// Fires after [block] or [unblock] on this device, so open listings reload.
  Stream<void> get changes => _changes.stream;

  static const String _table = DatabaseTables.userBlocks;

  /// PostgREST error code for a unique constraint violation.
  static const String _uniqueViolation = '23505';

  /// The blocks between the two, in either direction (none, one or two rows).
  Future<List<UserBlockModel>> getBetween(String userId, String otherId) async {
    final rows = await _client
        .from(_table)
        .select()
        .or(
          'and(${JsonKeys.blockerId}.eq.$userId,'
          '${JsonKeys.blockedId}.eq.$otherId),'
          'and(${JsonKeys.blockerId}.eq.$otherId,'
          '${JsonKeys.blockedId}.eq.$userId)',
        );
    return rows.map(UserBlockModel.fromJson).toList();
  }

  /// Whether [userId] has blocked [otherId].
  Future<bool> isBlockedByMe(String userId, String otherId) async {
    final blocks = await getBetween(userId, otherId);
    return blocks.any((block) => block.blockerId == userId);
  }

  /// Whether [otherId] has blocked [userId].
  Future<bool> hasBlockedMe(String userId, String otherId) async {
    final blocks = await getBetween(userId, otherId);
    return blocks.any((block) => block.blockerId == otherId);
  }

  /// Whether either one has blocked the other.
  Future<bool> isBlockedEitherWay(String userId, String otherId) async =>
      (await getBetween(userId, otherId)).isNotEmpty;

  /// Ids of every account [userId] has blocked or been blocked by.
  Future<Set<String>> getBlockedUserIds(String userId) async {
    final rows = await _client.from(_table).select();
    return {
      for (final block in rows.map(UserBlockModel.fromJson))
        block.blockerId == userId ? block.blockedId : block.blockerId,
    };
  }

  /// The accounts the signed-in user has blocked, newest first.
  Future<List<BlockedUserModel>> getBlockedUsers() async {
    final rows = await _client.rpc<List<dynamic>>(
      DatabaseFunctions.getMyBlockedUsers,
    );
    return rows
        .map((row) => BlockedUserModel.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  /// Safe to repeat.
  Future<void> block(String userId, String otherId) async {
    try {
      await _client.from(_table).insert({
        JsonKeys.blockerId: userId,
        JsonKeys.blockedId: otherId,
      });
    } on PostgrestException catch (e) {
      if (e.code != _uniqueViolation) rethrow;
    }
    _changes.add(null);
  }

  /// Removes only [userId]'s block; one made by [otherId] stays. Safe to repeat.
  Future<void> unblock(String userId, String otherId) async {
    await _client
        .from(_table)
        .delete()
        .eq(JsonKeys.blockerId, userId)
        .eq(JsonKeys.blockedId, otherId);
    _changes.add(null);
  }

  /// Blocks or unblocks [otherId]; returns whether they are now blocked.
  Future<bool> toggle(String userId, String otherId) async {
    final wasBlocked = await isBlockedByMe(userId, otherId);
    await (wasBlocked ? unblock(userId, otherId) : block(userId, otherId));
    return !wasBlocked;
  }

  /// Fires when a block involving the user is added, and on every (re)connect.
  Stream<void> watchChanges() => watchRowChanges(_client, table: _table);

  /// Ids of removed blocks, of any user.
  Stream<String> watchDeleted() =>
      watchRowDeletes(_client, table: _table, column: JsonKeys.id);
}
