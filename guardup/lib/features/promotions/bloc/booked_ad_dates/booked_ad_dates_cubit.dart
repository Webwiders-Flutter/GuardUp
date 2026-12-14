import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/ad_run.model.dart';
import '../../data/repositories/promotion.repository.dart';

/// The days a company's ads already take, so a new one cannot be put on them.
class BookedAdDatesCubit extends Cubit<ApiState<List<AdRun>>> {
  BookedAdDatesCubit(this._repository, {required this.companyId})
    : super(const ApiState.initial());

  final PromotionRepository _repository;
  final String companyId;

  /// Only the latest of overlapping loads may answer.
  int _latest = 0;

  Future<void> load() async {
    final request = ++_latest;
    emit(const ApiState.loading());
    try {
      final runs = await asyncHandler(
        () => _repository.getUnexpiredRuns(companyId),
      );
      if (isClosed || request != _latest) return;
      emit(ApiState.success(runs));
    } on ApiException catch (e) {
      if (isClosed || request != _latest) return;
      emit(ApiState.failure(e.message, error: e));
    }
  }
}
