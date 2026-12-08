import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/user_block.repository.dart';
import 'blocked_users_state.dart';

export 'blocked_users_state.dart';

/// Lists the accounts the signed-in user has blocked, and unblocks them.
class BlockedUsersCubit extends Cubit<BlockedUsersState> {
  BlockedUsersCubit(this._repository, {required this._userId})
    : super(const BlockedUsersState());

  final UserBlockRepository _repository;
  final String _userId;

  /// Counts loads, so an older one cannot bring back an unblocked account.
  int _request = 0;

  Future<void> load() async {
    final request = ++_request;
    // A refresh keeps what is on screen.
    if (!state.users.isSuccess) {
      emit(state.copyWith(users: const ApiState.loading()));
    }
    try {
      final users = await asyncHandler(_repository.getBlockedUsers);
      if (isClosed || request != _request) return;
      emit(state.copyWith(users: ApiState.success(users)));
    } on ApiException catch (e) {
      if (isClosed || request != _request) return;
      emit(
        state.users.isSuccess
            ? state.copyWith(action: ApiState.failure(e.message, error: e))
            : state.copyWith(users: ApiState.failure(e.message, error: e)),
      );
    }
  }

  Future<void> unblock(String otherId) async {
    if (state.unblockingIds.contains(otherId)) return;
    emit(
      state.copyWith(
        unblockingIds: {...state.unblockingIds, otherId},
        action: const ApiState.initial(),
      ),
    );
    try {
      await asyncHandler(() => _repository.unblock(_userId, otherId));
      if (isClosed) return;
      _request++;
      emit(
        state.copyWith(
          users: ApiState.success([
            for (final user in state.users.dataOrNull ?? const [])
              if (user.userId != otherId) user,
          ]),
          unblockingIds: {...state.unblockingIds}..remove(otherId),
          action: const ApiState.success(null),
        ),
      );
    } on ApiException catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          unblockingIds: {...state.unblockingIds}..remove(otherId),
          action: ApiState.failure(e.message, error: e),
        ),
      );
    }
  }
}
