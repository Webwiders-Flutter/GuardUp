import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/features/booking/data/models/booking.model.dart';
import '/features/booking/data/repositories/booking.repository.dart';
import '../../data/repositories/user_block.repository.dart';
import 'user_block_state.dart';

export 'user_block_state.dart';

/// Whether the signed-in user and one other account have blocked each other,
/// kept up to date, with block and unblock.
class UserBlockCubit extends Cubit<UserBlockState> {
  UserBlockCubit(this._repository, this._bookings, {required String userId})
    : super(UserBlockState(userId: userId));

  final UserBlockRepository _repository;
  final BookingRepository _bookings;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  String? _otherId;

  /// Counts loads, so a slow older one cannot overwrite a newer result.
  int _request = 0;

  /// Starts following the blocks with [otherId]. Safe to repeat.
  Future<void> open(String otherId) async {
    if (otherId == _otherId) return;
    _otherId = otherId;
    _cancelSubscriptions();
    _subscriptions.addAll([
      _repository.watchChanges().listen((_) => load()),
      _repository.watchDeleted().listen((id) {
        final known = state.blocks.dataOrNull ?? const [];
        if (known.any((block) => block.id == id)) load();
      }),
    ]);
    await load();
  }

  /// Reads the current blocks. Call again to retry after a failure.
  Future<void> load() async {
    final otherId = _otherId;
    if (otherId == null || isClosed) return;
    final request = ++_request;
    // A reload keeps what is on screen.
    if (!state.blocks.isSuccess) {
      emit(state.copyWith(blocks: const ApiState.loading()));
    }
    try {
      final blocks = await asyncHandler(
        () => _repository.getBetween(state.userId, otherId),
      );
      if (isClosed || request != _request) return;
      emit(state.copyWith(blocks: ApiState.success(blocks)));
    } on ApiException catch (e) {
      if (isClosed || request != _request || state.blocks.isSuccess) return;
      emit(state.copyWith(blocks: ApiState.failure(e.message, error: e)));
    }
  }

  /// The PENDING bookings that blocking would reject, to show before asking.
  /// Throws an [ApiException] when they cannot be loaded.
  Future<List<BookingModel>> getPendingBookings() async {
    final otherId = _otherId;
    if (otherId == null) return const [];
    emit(state.copyWith(action: const ApiState.loading()));
    try {
      return await asyncHandler(
        () => _bookings.getPendingBookingsWith(otherId),
      );
    } finally {
      if (!isClosed) emit(state.copyWith(action: const ApiState.initial()));
    }
  }

  Future<void> block() =>
      _change((otherId) => _repository.block(state.userId, otherId));

  Future<void> unblock() =>
      _change((otherId) => _repository.unblock(state.userId, otherId));

  Future<void> toggle() => state.isBlockedByMe ? unblock() : block();

  Future<void> _change(Future<void> Function(String otherId) change) async {
    final otherId = _otherId;
    if (otherId == null || state.action.isLoading) return;
    emit(state.copyWith(action: const ApiState.loading()));
    try {
      await asyncHandler(() => change(otherId));
      await load();
      if (!isClosed) {
        emit(state.copyWith(action: const ApiState.success(null)));
      }
    } on ApiException catch (e) {
      if (isClosed) return;
      emit(state.copyWith(action: ApiState.failure(e.message, error: e)));
    }
  }

  void _cancelSubscriptions() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
  }

  @override
  Future<void> close() {
    _cancelSubscriptions();
    return super.close();
  }
}
