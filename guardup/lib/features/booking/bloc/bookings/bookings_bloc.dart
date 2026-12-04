import 'package:bloc_concurrency/bloc_concurrency.dart';

import '/shared/bloc/pagination/paginated_bloc.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_filters.model.dart';
import '../../data/repositories/booking.repository.dart';

typedef BookingsState = PaginatedState<BookingModel, BookingFilters>;

/// Dispatched when booking list filters change.
final class BookingFiltersChanged extends PaginationEvent {
  const BookingFiltersChanged(this.filters);

  final BookingFilters filters;

  @override
  List<Object?> get props => [filters];
}

/// Paginated bloc for listing bookings for customers, bodyguards, or companies.
class BookingsBloc extends PaginatedBloc<BookingModel, BookingFilters> {
  BookingsBloc(
    this._repository, {
    super.initialFilters = const BookingFilters(),
    super.pageSize,
  }) {
    on<BookingFiltersChanged>(
      (event, emit) => applyFilters(event.filters, emit),
      transformer: restartable(),
    );
  }

  final BookingRepository _repository;

  @override
  Future<({List<BookingModel> data, int total})> fetchPage({
    required int page,
    required int pageSize,
    required BookingFilters filters,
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
