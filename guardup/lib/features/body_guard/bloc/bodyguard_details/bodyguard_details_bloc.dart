import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/features/saved/saved.dart';
import '../../data/models/body_guard.model.dart';
import '../../data/repositories/bodyguard.repository.dart';
import 'bodyguard_details_event.dart';
import 'bodyguard_details_state.dart';

export 'bodyguard_details_event.dart';
export 'bodyguard_details_state.dart';

/// Loads full details (company, services, documents, availabilities) for a
/// bodyguard by [bodyguardId], optionally seeded with a [preview] model.
///
/// [BodyguardDetailsSaveToggled] saves / unsaves the guard for the signed-in
/// customer: `guard.isSaved` flips optimistically and reverts on failure.
class BodyguardDetailsBloc
    extends Bloc<BodyguardDetailsEvent, BodyguardDetailsState> {
  BodyguardDetailsBloc(
    this._repository, {
    required this._savedRepository,
    required this._getCurrentUserId,
    required this.bodyguardId,
    BodyGuardModel? preview,
  }) : super(BodyguardDetailsState(guard: preview)) {
    on<BodyguardDetailsStarted>(
      (_, emit) => _load(emit),
      transformer: restartable(),
    );
    on<BodyguardDetailsRefreshed>(
      (_, emit) => _load(emit),
      transformer: restartable(),
    );
    on<BodyguardDetailsSaveToggled>(_onSaveToggled, transformer: sequential());
  }

  final BodyguardRepository _repository;
  final SavedRepository _savedRepository;
  final String? Function() _getCurrentUserId;
  final String bodyguardId;

  Future<void> _load(Emitter<BodyguardDetailsState> emit) async {
    if (bodyguardId.isEmpty) {
      if (state.guard == null) {
        emit(
          state.copyWith(
            status: const ApiState.failure('Bodyguard not found.'),
          ),
        );
      } else {
        emit(state.copyWith(status: ApiState.success(state.guard!)));
      }
      return;
    }

    emit(state.copyWith(status: ApiState.loading(previousData: state.guard)));

    try {
      final detailed = await asyncHandler(
        () => _repository.getDetails(bodyguardId),
      );
      emit(
        BodyguardDetailsState(
          guard: detailed,
          status: ApiState.success(detailed),
        ),
      );
    } on ApiException catch (e) {
      emit(
        state.copyWith(
          status: ApiState.failure(
            e.message,
            error: e,
            previousData: state.guard,
          ),
        ),
      );
    }
  }

  Future<void> _onSaveToggled(
    BodyguardDetailsSaveToggled event,
    Emitter<BodyguardDetailsState> emit,
  ) async {
    final guard = state.guard;
    if (guard == null) return;
    final isSaved = !guard.isSaved;

    emit(
      state.copyWith(
        guard: guard.copyWith(isSaved: isSaved),
        actionStatus: const ApiState.loading(),
      ),
    );

    try {
      await asyncHandler(() async {
        final customerId = _getCurrentUserId();
        if (customerId == null || customerId.isEmpty) {
          throw ApiException(
            'Your session has expired. Please sign in again.',
            type: ApiErrorType.unauthorized,
          );
        }
        await _savedRepository.toggleSave(
          customerId: customerId,
          referenceId: guard.id,
          referenceType: SavedReferenceType.guard,
          isSaved: isSaved,
        );
      });
      emit(state.copyWith(actionStatus: const ApiState.success(null)));
    } on ApiException catch (e) {
      emit(
        state.copyWith(
          guard: state.guard?.copyWith(isSaved: !isSaved),
          actionStatus: ApiState.failure(e.message, error: e),
        ),
      );
    }
  }
}
