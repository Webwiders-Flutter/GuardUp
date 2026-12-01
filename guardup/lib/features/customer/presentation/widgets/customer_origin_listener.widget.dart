import 'package:flutter_bloc/flutter_bloc.dart';

import '/features/body_guard/body_guard.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/models/geo_point.model.dart';
import '../../bloc/customer_location/customer_location_cubit.dart';

/// Measures bodyguard distances from the customer's position, unless the
/// customer searched around a chosen area ([BodyguardFilters.area]).
extension CustomerOriginFilters on BodyguardFilters {
  BodyguardFilters withCustomerOrigin(GeoPoint? point) =>
      area != null ? this : copyWith(origin: point);
}

/// Feeds the customer's resolved position ([CustomerLocationCubit]) into the
/// nearest [BodyguardsBloc] as its distance origin, which reloads the list.
///
/// The screen creates the bloc with the position it already has and loads
/// right away when the location is settled; otherwise this listener starts
/// the first load once it settles (without distances if no position was
/// found).
class CustomerOriginListener
    extends BlocListener<CustomerLocationCubit, CustomerLocationState> {
  CustomerOriginListener({super.key, super.child})
    : super(
        listenWhen: (previous, current) =>
            current.isSettled &&
            (!previous.isSettled || previous.point != current.point),
        listener: (context, location) {
          final bloc = context.read<BodyguardsBloc>();
          final filters = bloc.state.filters;
          final next = filters.withCustomerOrigin(location.point);

          if (next != filters) {
            bloc.add(BodyguardsFiltersChanged(next));
          } else if (bloc.state.pagination.status.isInitial) {
            bloc.add(const PaginationLoadRequested());
          }
        },
      );
}
