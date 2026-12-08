import 'package:equatable/equatable.dart';

import '/core/state/api_state.dart';
import '../../data/models/blocked_user.model.dart';

/// The accounts the signed-in user has blocked.
class BlockedUsersState extends Equatable {
  const BlockedUsersState({
    this.users = const ApiState.initial(),
    this.unblockingIds = const {},
    this.action = const ApiState.initial(),
  });

  final ApiState<List<BlockedUserModel>> users;

  /// Accounts being unblocked right now.
  final Set<String> unblockingIds;

  /// The last unblock.
  final ApiState<void> action;

  BlockedUsersState copyWith({
    ApiState<List<BlockedUserModel>>? users,
    Set<String>? unblockingIds,
    ApiState<void>? action,
  }) => BlockedUsersState(
    users: users ?? this.users,
    unblockingIds: unblockingIds ?? this.unblockingIds,
    action: action ?? this.action,
  );

  @override
  List<Object?> get props => [users, unblockingIds, action];
}
