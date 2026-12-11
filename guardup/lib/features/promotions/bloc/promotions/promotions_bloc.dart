import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/shared/bloc/pagination/paginated_bloc.dart';
import '/shared/widgets/pagination/pagination.state.dart';
import '../../data/enums/promotion_status.enum.dart';
import '../../data/enums/promotion_tab.enum.dart';
import '../../data/models/promotion.model.dart';
import '../../data/models/promotion_filters.model.dart';
import '../../data/repositories/promotion.repository.dart';

typedef PromotionsState = PaginatedState<PromotionModel, PromotionFilters>;

/// Dispatched when the company selects another tab.
final class PromotionsTabChanged extends PaginationEvent {
  const PromotionsTabChanged(this.tab);

  final PromotionTab tab;

  @override
  List<Object?> get props => [tab];
}

/// Dispatched when the company switches one of its ads on or off.
final class PromotionActiveToggled extends PaginationEvent {
  const PromotionActiveToggled(this.promotion);

  final PromotionModel promotion;

  @override
  List<Object?> get props => [promotion];
}

/// Paginated list of a company's own ads.
class PromotionsBloc extends PaginatedBloc<PromotionModel, PromotionFilters> {
  PromotionsBloc(
    this._repository, {
    required String companyId,
    PromotionTab initialTab = PromotionTab.current,
    super.pageSize,
  }) : super(
         initialFilters: PromotionFilters(
           companyId: companyId,
           tab: initialTab,
         ),
       ) {
    on<PromotionsTabChanged>(_onTabChanged, transformer: restartable());
    on<PromotionActiveToggled>(_onToggled, transformer: droppable());
  }

  final PromotionRepository _repository;

  @override
  Future<({List<PromotionModel> data, int total})> fetchPage({
    required int page,
    required int pageSize,
    required PromotionFilters filters,
    required String search,
  }) => _repository.getPaginated(
    page: page,
    pageSize: pageSize,
    filters: filters,
    search: search.isEmpty ? null : search,
  );

  Future<void> _onTabChanged(
    PromotionsTabChanged event,
    Emitter<PromotionsState> emit,
  ) {
    if (event.tab == state.filters.tab) return Future.value();
    // Another tab's ads must not stay on screen while this one loads.
    emit(
      state.copyWith(
        pagination: PaginationState<PromotionModel>(
          pageSize: state.pagination.pageSize,
        ),
      ),
    );
    return applyFilters(state.filters.copyWith(tab: event.tab), emit);
  }

  Future<void> _onToggled(
    PromotionActiveToggled event,
    Emitter<PromotionsState> emit,
  ) async {
    final promotion = event.promotion;
    if (promotion.status.isBlocked) return;

    emit(state.copyWith(actionStatus: const ApiState.loading()));
    try {
      final updated = await asyncHandler(
        () => _repository.setStatus(
          promotion.id,
          promotion.status.isActive
              ? PromotionStatus.deactive
              : PromotionStatus.active,
        ),
      );
      emit(
        state.copyWith(
          pagination:
              state.filters.tab == PromotionTab.forStatus(updated.status)
              ? state.pagination.copyWith(
                  items: state.pagination.items
                      .map((p) => p.id == updated.id ? updated : p)
                      .toList(),
                )
              : removeWhere((p) => p.id == updated.id),
          actionStatus: const ApiState.success(null),
        ),
      );
    } on ApiException catch (e) {
      emit(state.copyWith(actionStatus: ApiState.failure(e.message, error: e)));
    }
  }
}
