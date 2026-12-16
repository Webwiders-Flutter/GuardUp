import '/shared/bloc/pagination/paginated_bloc.dart';
import '../../data/models/review.model.dart';
import '../../data/models/review_filters.model.dart';
import '../../data/repositories/review.repository.dart';

typedef ReviewsState = PaginatedState<ReviewModel, ReviewFilters>;

/// The reviews of one guard or company (set by the filters), newest first.
/// Search is not offered on reviews, so the search term stays empty.
class ReviewsBloc extends PaginatedBloc<ReviewModel, ReviewFilters> {
  ReviewsBloc(
    this._repository, {
    required super.initialFilters,
    super.pageSize,
  });

  final ReviewRepository _repository;

  @override
  Future<({List<ReviewModel> data, int total})> fetchPage({
    required int page,
    required int pageSize,
    required ReviewFilters filters,
    required String search,
  }) {
    return _repository.getPaginated(
      page: page,
      pageSize: pageSize,
      filters: filters,
      search: search.isEmpty ? null : search,
    );
  }
}
