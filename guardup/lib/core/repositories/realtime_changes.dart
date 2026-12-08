import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

int _channelCount = 0;

/// Row changes of [table] that the signed-in user is allowed to read.
///
/// Emits the new row for each insert or update, and `null` every time the
/// channel (re)connects, when the listener should fetch what it may have missed.
Stream<Map<String, dynamic>?> watchRowChanges(
  SupabaseClient client, {
  required String table,
  String? filterColumn,
  String? filterValue,
}) {
  RealtimeChannel? channel;
  // Lives as long as its listener: cancelling removes the channel.
  // ignore: close_sinks
  late final StreamController<Map<String, dynamic>?> controller;

  controller = StreamController<Map<String, dynamic>?>(
    onListen: () {
      channel = client
          .channel('$table:${++_channelCount}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            filter: filterColumn == null || filterValue == null
                ? null
                : PostgresChangeFilter(
                    type: PostgresChangeFilterType.eq,
                    column: filterColumn,
                    value: filterValue,
                  ),
            callback: (payload) {
              // Deletes carry no new row.
              if (payload.newRecord.isNotEmpty && !controller.isClosed) {
                controller.add(payload.newRecord);
              }
            },
          )
          .subscribe((status, _) {
            if (status == RealtimeSubscribeStatus.subscribed &&
                !controller.isClosed) {
              controller.add(null);
            }
          });
    },
    onCancel: () async {
      final active = channel;
      channel = null;
      if (active != null) await client.removeChannel(active);
    },
  );
  return controller.stream;
}

/// Primary keys ([column]) of rows deleted from [table].
///
/// Realtime cannot filter deletes or apply row level security to them, so this
/// reports every deleted row, with its primary key only. The listener ignores
/// the ones it does not hold.
Stream<String> watchRowDeletes(
  SupabaseClient client, {
  required String table,
  required String column,
}) {
  RealtimeChannel? channel;
  // Lives as long as its listener: cancelling removes the channel.
  // ignore: close_sinks
  late final StreamController<String> controller;

  controller = StreamController<String>(
    onListen: () {
      channel = client
          .channel('$table:delete:${++_channelCount}')
          .onPostgresChanges(
            event: PostgresChangeEvent.delete,
            schema: 'public',
            table: table,
            callback: (payload) {
              final key = payload.oldRecord[column];
              if (key is String && !controller.isClosed) controller.add(key);
            },
          )
          .subscribe();
    },
    onCancel: () async {
      final active = channel;
      channel = null;
      if (active != null) await client.removeChannel(active);
    },
  );
  return controller.stream;
}
