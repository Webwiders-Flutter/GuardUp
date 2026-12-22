import '/shared/bloc/pagination/paginated_bloc.dart';
import '../../data/models/withdrawal_request.model.dart';
import '../../data/repositories/withdrawal.repository.dart';

typedef WithdrawalsState = PaginatedState<WithdrawalRequestModel, Null>;

/// The signed-in user's withdrawal history: paginated, newest first.
class WithdrawalsBloc extends PaginatedBloc<WithdrawalRequestModel, Null> {
  WithdrawalsBloc(this._repository, {super.pageSize})
    : super(initialFilters: null);

  final WithdrawalRepository _repository;

  @override
  Future<({List<WithdrawalRequestModel> data, int total})> fetchPage({
    required int page,
    required int pageSize,
    required Null filters,
    required String search,
  }) => _repository.getMine(
    page: page,
    pageSize: pageSize,
    search: search.isEmpty ? null : search,
  );
}
