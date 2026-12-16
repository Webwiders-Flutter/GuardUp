import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/review_request.model.dart';
import '../../data/repositories/review.repository.dart';
import 'review_form_event.dart';
import 'review_form_state.dart';

export 'review_form_event.dart';
export 'review_form_state.dart';

/// The Rate & Review popup of one completed booking.
class ReviewFormBloc extends Bloc<ReviewFormEvent, ReviewFormState> {
  ReviewFormBloc(
    this._repository, {
    required this.bookingId,
    required this.customerId,
  }) : super(const ReviewFormState()) {
    on<ReviewRatingChanged>(_onRatingChanged);
    on<ReviewSubmitted>(_onSubmitted, transformer: droppable());
  }

  final ReviewRepository _repository;
  final String bookingId;

  /// The signed-in customer.
  final String customerId;

  void _onRatingChanged(
    ReviewRatingChanged event,
    Emitter<ReviewFormState> emit,
  ) {
    if (state.isSubmitting) return;
    emit(state.copyWith(rating: event.rating.clamp(1, 5)));
  }

  Future<void> _onSubmitted(
    ReviewSubmitted event,
    Emitter<ReviewFormState> emit,
  ) async {
    if (!state.canSubmit) return;
    emit(state.copyWith(submitStatus: const ApiState.loading()));

    try {
      final review = await asyncHandler(
        () => _repository.create(
          ReviewRequest(
            bookingId: bookingId,
            customerId: customerId,
            rating: state.rating,
            reviewText: event.text,
          ),
        ),
      );
      emit(state.copyWith(submitStatus: ApiState.success(review)));
    } on ApiException catch (e) {
      emit(state.copyWith(submitStatus: ApiState.failure(e.message, error: e)));
    }
  }
}
