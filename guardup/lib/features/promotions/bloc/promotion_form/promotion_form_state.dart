import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart';

import '/core/state/api_state.dart';
import '../../data/models/promotion.model.dart';

class PromotionFormState extends Equatable {
  const PromotionFormState({
    this.pickedImage,
    this.submitStatus = const ApiState.initial(),
  });

  /// Newly chosen banner, not uploaded yet.
  final XFile? pickedImage;
  final ApiState<PromotionModel> submitStatus;

  PromotionFormState copyWith({
    XFile? pickedImage,
    ApiState<PromotionModel>? submitStatus,
  }) => PromotionFormState(
    pickedImage: pickedImage ?? this.pickedImage,
    submitStatus: submitStatus ?? this.submitStatus,
  );

  @override
  List<Object?> get props => [pickedImage?.path, submitStatus];
}
