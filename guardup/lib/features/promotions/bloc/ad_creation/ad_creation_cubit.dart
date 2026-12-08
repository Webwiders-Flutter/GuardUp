import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/promotion.repository.dart';

/// Whether the company can create an ad now: it may have only one that has not
/// expired. The data is `true` only after the check succeeded.
class AdCreationCubit extends Cubit<ApiState<bool>> {
  AdCreationCubit(this._repository, {required this.companyId})
    : super(const ApiState.initial());

  final PromotionRepository _repository;
  final String companyId;

  /// Only the latest of overlapping checks may answer.
  int _latest = 0;

  Future<void> check() async {
    final request = ++_latest;
    emit(const ApiState.loading());
    try {
      final hasAd = await asyncHandler(
        () => _repository.hasUnexpired(companyId),
      );
      if (isClosed || request != _latest) return;
      emit(ApiState.success(!hasAd));
    } on ApiException catch (e) {
      if (isClosed || request != _latest) return;
      emit(ApiState.failure(e.message, error: e));
    }
  }
}
