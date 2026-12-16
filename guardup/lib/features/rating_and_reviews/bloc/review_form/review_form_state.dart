import 'package:equatable/equatable.dart';

import '/core/state/api_state.dart';
import '../../data/models/review.model.dart';

class ReviewFormState extends Equatable {
  const ReviewFormState({
    this.rating = 0,
    this.submitStatus = const ApiState.initial(),
  });

  /// 0 until a star is chosen.
  final int rating;

  /// The saved review once the submit succeeded.
  final ApiState<ReviewModel> submitStatus;

  bool get isSubmitting => submitStatus.isLoading;

  bool get canSubmit => rating > 0 && !isSubmitting;

  ReviewFormState copyWith({
    int? rating,
    ApiState<ReviewModel>? submitStatus,
  }) => ReviewFormState(
    rating: rating ?? this.rating,
    submitStatus: submitStatus ?? this.submitStatus,
  );

  @override
  List<Object?> get props => [rating, submitStatus];
}
