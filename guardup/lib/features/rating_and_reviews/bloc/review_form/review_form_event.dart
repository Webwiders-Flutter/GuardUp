import 'package:equatable/equatable.dart';

sealed class ReviewFormEvent extends Equatable {
  const ReviewFormEvent();

  @override
  List<Object?> get props => [];
}

/// The customer tapped a star (1 to 5).
final class ReviewRatingChanged extends ReviewFormEvent {
  const ReviewRatingChanged(this.rating);

  final int rating;

  @override
  List<Object?> get props => [rating];
}

/// The customer tapped Submit. [text] is optional.
final class ReviewSubmitted extends ReviewFormEvent {
  const ReviewSubmitted({this.text});

  final String? text;

  @override
  List<Object?> get props => [text];
}
