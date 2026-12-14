import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart';

sealed class PromotionFormEvent extends Equatable {
  const PromotionFormEvent();

  @override
  List<Object?> get props => [];
}

final class PromotionFormImagePicked extends PromotionFormEvent {
  const PromotionFormImagePicked(this.image);

  final XFile image;

  @override
  List<Object?> get props => [image.path];
}

/// Takes the banner off; the ad is then saved without one.
final class PromotionFormImageRemoved extends PromotionFormEvent {
  const PromotionFormImageRemoved();
}

/// Saves the ad. For a new one, dispatched only after the user agreed to pay.
final class PromotionFormSubmitted extends PromotionFormEvent {
  const PromotionFormSubmitted({
    required this.title,
    this.description,
    this.startDate,
    this.endDate,
  });

  final String title;
  final String? description;

  /// First and last day the ad runs; required for a new ad.
  final DateTime? startDate;
  final DateTime? endDate;

  @override
  List<Object?> get props => [title, description, startDate, endDate];
}
