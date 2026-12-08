import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/features/saved/saved.dart';
import '/shared/bloc/pagination/paginated_bloc.dart';
import '/shared/widgets/pagination/pagination.state.dart';
import '../../data/models/body_guard.model.dart';
import '../../data/models/bodyguard_filters.model.dart';
import '../../data/repositories/bodyguard.repository.dart';

typedef BodyguardsState = PaginatedState<BodyGuardModel, BodyguardFilters>;

/// Dispatched when filters for bodyguard listings change.
final class BodyguardsFiltersChanged extends PaginationEvent {
  const BodyguardsFiltersChanged(this.filters);

  final BodyguardFilters filters;

  @override
  List<Object?> get props => [filters];
}

/// Dispatched when the customer taps the heart on a bodyguard card.
final class BodyguardSaveToggled extends PaginationEvent {
  const BodyguardSaveToggled(this.bodyguard);

  final BodyGuardModel bodyguard;

  @override
  List<Object?> get props => [bodyguard];
}

/// A save / unsave written anywhere in the app (`SavedRepository.changes`).
final class _BodyguardSavedChanged extends PaginationEvent {
  const _BodyguardSavedChanged(this.change);

  final SavedChange change;

  @override
  List<Object?> get props => [change];
}

/// Paginated bloc for browsing, searching and filtering bodyguards.
///
/// Defaults to [BodyguardFilters.customerDefault] (ACTIVE solo guards); pass
/// other `initialFilters` (e.g. a company's roster, [BodyguardFilters.myGuards])
/// or dispatch [BodyguardsFiltersChanged].
///
/// Hearts: [BodyguardSaveToggled] flips `isSaved` optimistically and reverts on
/// failure (`actionStatus` carries the error). Saves made on other screens
/// arrive through `SavedRepository.changes`; with `savedOnly` filters an
/// unsaved guard leaves the list and a newly saved one reloads it.
///
/// A block or unblock (`blockChanges`) reloads lists with `excludeBlocked`.
class BodyguardsBloc extends PaginatedBloc<BodyGuardModel, BodyguardFilters> {
  BodyguardsBloc(
    this._repository, {
    required this._savedRepository,
    required this._getCurrentUserId,
    Stream<void>? blockChanges,
    super.initialFilters = BodyguardFilters.customerDefault,
    super.pageSize,
  }) {
    on<BodyguardsFiltersChanged>(
      (event, emit) => applyFilters(event.filters, emit),
      transformer: restartable(),
    );
    on<BodyguardSaveToggled>(_onSaveToggled, transformer: sequential());
    on<_BodyguardSavedChanged>(_onSavedChanged, transformer: sequential());

    _savedSubscription = _savedRepository.changes
        .where((change) => change.referenceType.isGuard)
        .listen((change) => add(_BodyguardSavedChanged(change)));
    _blockSubscription = blockChanges?.listen((_) {
      if (state.filters.excludeBlocked) add(const PaginationLoadRequested());
    });
  }

  final BodyguardRepository _repository;
  final SavedRepository _savedRepository;
  final String? Function() _getCurrentUserId;
  late final StreamSubscription<SavedChange> _savedSubscription;
  StreamSubscription<void>? _blockSubscription;

  @override
  Future<({List<BodyGuardModel> data, int total})> fetchPage({
    required int page,
    required int pageSize,
    required BodyguardFilters filters,
    required String search,
  }) {
    return _repository.getPaginated(
      page: page,
      pageSize: pageSize,
      filters: filters,
      search: search.isEmpty ? null : search,
    );
  }

  Future<void> _onSaveToggled(
    BodyguardSaveToggled event,
    Emitter<BodyguardsState> emit,
  ) async {
    final id = event.bodyguard.id;
    final current = state.pagination.items.where((g) => g.id == id).firstOrNull;
    final isSaved = !(current ?? event.bodyguard).isSaved;

    emit(
      state.copyWith(
        pagination: _withSaved(id, isSaved),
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
          referenceId: id,
          referenceType: SavedReferenceType.guard,
          isSaved: isSaved,
        );
      });
      emit(state.copyWith(actionStatus: const ApiState.success(null)));
    } on ApiException catch (e) {
      emit(
        state.copyWith(
          pagination: _withSaved(id, !isSaved),
          actionStatus: ApiState.failure(e.message, error: e),
        ),
      );
    }
  }

  Future<void> _onSavedChanged(
    _BodyguardSavedChanged event,
    Emitter<BodyguardsState> emit,
  ) async {
    final change = event.change;
    final id = change.referenceId;

    if (state.filters.savedOnly) {
      if (!change.isSaved) {
        emit(state.copyWith(pagination: removeWhere((g) => g.id == id)));
        return;
      }
      if (!state.pagination.items.any((g) => g.id == id)) {
        // Saved elsewhere: this list has no model for it yet.
        return load(emit);
      }
    }

    emit(state.copyWith(pagination: _withSaved(id, change.isSaved)));
  }

  PaginationState<BodyGuardModel> _withSaved(String id, bool isSaved) =>
      replaceWhere((g) => g.id == id, (g) => g.copyWith(isSaved: isSaved));

  @override
  Future<void> close() async {
    await _savedSubscription.cancel();
    await _blockSubscription?.cancel();
    return super.close();
  }
}
