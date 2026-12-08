import 'package:equatable/equatable.dart';

import '/core/state/api_state.dart';
import '../../data/models/user_block.model.dart';

/// Blocking between the signed-in user and one other account.
class UserBlockState extends Equatable {
  const UserBlockState({
    this.userId = '',
    this.blocks = const ApiState.initial(),
    this.action = const ApiState.initial(),
  });

  final String userId;

  /// The blocks between the two, in either direction.
  final ApiState<List<UserBlockModel>> blocks;

  /// The last block or unblock.
  final ApiState<void> action;

  List<UserBlockModel> get _rows => blocks.dataOrNull ?? const [];

  bool get isBlockedByMe => _rows.any((b) => b.blockerId == userId);
  bool get hasBlockedMe => _rows.any((b) => b.blockedId == userId);
  bool get isBlocked => _rows.isNotEmpty;

  UserBlockState copyWith({
    ApiState<List<UserBlockModel>>? blocks,
    ApiState<void>? action,
  }) => UserBlockState(
    userId: userId,
    blocks: blocks ?? this.blocks,
    action: action ?? this.action,
  );

  @override
  List<Object?> get props => [userId, blocks, action];
}
