import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/logger/app_logger.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/conversation.repository.dart';

/// Unread chat messages of the signed-in user, for the Chat tab badge.
class UnreadMessageCountCubit extends Cubit<int> {
  UnreadMessageCountCubit(this._repository) : super(0);

  final ConversationRepository _repository;
  StreamSubscription<String?>? _changes;
  String? _userId;

  /// Loads the count for [userId] and keeps it up to date.
  Future<void> start(String userId) async {
    if (userId.isEmpty) return stop();
    if (userId != _userId) {
      await _changes?.cancel();
      _userId = userId;
      emit(0);
      _changes = _repository.watchChanges().listen((_) => refresh());
    }
    await refresh();
  }

  Future<void> refresh() async {
    final userId = _userId;
    if (userId == null) return;
    try {
      final count = await asyncHandler(
        () => _repository.getUnreadCount(userId),
      );
      // Ignore a result for a user who signed out meanwhile.
      if (!isClosed && userId == _userId) emit(count);
    } on ApiException catch (e) {
      AppLogger.w(
        'Failed to load unread message count: ${e.message}',
        tag: 'UnreadMessageCountCubit',
      );
    }
  }

  /// Stops listening and clears the badge (sign out).
  Future<void> stop() async {
    _userId = null;
    emit(0);
    await _changes?.cancel();
    _changes = null;
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
