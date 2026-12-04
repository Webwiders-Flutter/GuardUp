import 'package:equatable/equatable.dart';

import '/core/state/api_state.dart';
import '../../data/models/body_guard.model.dart';

class BodyguardDetailsState extends Equatable {
  const BodyguardDetailsState({
    this.status = const ApiState.initial(),
    this.guard,
    this.actionStatus = const ApiState.initial(),
  });

  final ApiState<BodyGuardModel> status;

  /// Latest loaded or preview bodyguard model so the UI can render immediately
  /// while full joined details load in the background.
  final BodyGuardModel? guard;

  /// Save / unsave (heart). Goes `loading → success | failure` on every tap
  /// so listeners fire even for repeated identical failures.
  final ApiState<void> actionStatus;

  bool get isLoading => status.isLoading && guard == null;
  bool get isRefreshing => status.isLoading && guard != null;
  bool get isFailure => status.isFailure && guard == null;

  BodyguardDetailsState copyWith({
    ApiState<BodyGuardModel>? status,
    BodyGuardModel? guard,
    ApiState<void>? actionStatus,
  }) {
    return BodyguardDetailsState(
      status: status ?? this.status,
      guard: guard ?? this.guard,
      actionStatus: actionStatus ?? this.actionStatus,
    );
  }

  @override
  List<Object?> get props => [status, guard, actionStatus];
}
