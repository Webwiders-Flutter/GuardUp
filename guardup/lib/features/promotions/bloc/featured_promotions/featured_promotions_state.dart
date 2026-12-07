import 'package:equatable/equatable.dart';

import '/core/state/api_state.dart';
import '../../data/models/promotion.model.dart';

class FeaturedPromotionsState extends Equatable {
  const FeaturedPromotionsState({this.status = const ApiState.initial()});

  final ApiState<List<PromotionModel>> status;

  /// The ads to show; the previous set stays while reloading or after a
  /// failed reload.
  List<PromotionModel> get promotions => status.dataOrNull ?? const [];

  /// Loading with nothing to show yet.
  bool get isFirstLoad => status.isLoading && status.dataOrNull == null;

  @override
  List<Object?> get props => [status];
}
