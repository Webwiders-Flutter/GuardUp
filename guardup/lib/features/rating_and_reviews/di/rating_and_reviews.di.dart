import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../bloc/review_form/review_form_bloc.dart';
import '../bloc/reviews/reviews_bloc.dart';
import '../data/models/review_filters.model.dart';
import '../data/repositories/review.repository.dart';

void registerRatingAndReviewsDependencies(GetIt sl) {
  sl.registerLazySingleton<ReviewRepository>(
    () => ReviewRepository(sl<SupabaseClient>()),
  );
  // The parameter says whose reviews to list.
  sl.registerFactoryParam<ReviewsBloc, ReviewFilters, void>(
    (filters, _) =>
        ReviewsBloc(sl<ReviewRepository>(), initialFilters: filters),
  );
  // Parameters: the booking id and the signed-in customer's id.
  sl.registerFactoryParam<ReviewFormBloc, String, String>(
    (bookingId, customerId) => ReviewFormBloc(
      sl<ReviewRepository>(),
      bookingId: bookingId,
      customerId: customerId,
    ),
  );
}
