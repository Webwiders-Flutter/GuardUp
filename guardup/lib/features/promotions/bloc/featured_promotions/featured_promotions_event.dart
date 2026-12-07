import 'package:equatable/equatable.dart';

sealed class FeaturedPromotionsEvent extends Equatable {
  const FeaturedPromotionsEvent();

  @override
  List<Object?> get props => [];
}

/// First load and every refresh; each one picks a new random set.
final class FeaturedPromotionsRequested extends FeaturedPromotionsEvent {
  const FeaturedPromotionsRequested();
}
