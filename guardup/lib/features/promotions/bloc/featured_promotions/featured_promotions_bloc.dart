import 'dart:async';

import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_constants.dart';
import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/promotion.repository.dart';
import 'featured_promotions_event.dart';
import 'featured_promotions_state.dart';

export 'featured_promotions_event.dart';
export 'featured_promotions_state.dart';

/// A small random set of running ads for the customer home slider. Not
/// paginated: one request, no total count.
class FeaturedPromotionsBloc
    extends Bloc<FeaturedPromotionsEvent, FeaturedPromotionsState> {
  FeaturedPromotionsBloc(this._repository, {Stream<void>? blockChanges})
    : super(const FeaturedPromotionsState()) {
    on<FeaturedPromotionsRequested>(_onRequested, transformer: restartable());
    _blockSubscription = blockChanges?.listen(
      (_) => add(const FeaturedPromotionsRequested()),
    );
  }

  final PromotionRepository _repository;
  StreamSubscription<void>? _blockSubscription;

  @override
  Future<void> close() async {
    await _blockSubscription?.cancel();
    return super.close();
  }

  Future<void> _onRequested(
    FeaturedPromotionsRequested event,
    Emitter<FeaturedPromotionsState> emit,
  ) async {
    final previous = state.status.dataOrNull;
    emit(
      FeaturedPromotionsState(status: ApiState.loading(previousData: previous)),
    );

    try {
      final promotions = await asyncHandler(
        () => _repository.getRandomLive(
          limit: AppConstants.featuredPromotionsLimit,
        ),
      );
      emit(FeaturedPromotionsState(status: ApiState.success(promotions)));
    } on ApiException catch (e) {
      emit(
        FeaturedPromotionsState(
          status: ApiState.failure(e.message, error: e, previousData: previous),
        ),
      );
    }
  }
}
