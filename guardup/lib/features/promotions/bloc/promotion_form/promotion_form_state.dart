import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart';

import '/core/state/api_state.dart';
import '../../data/models/promotion.model.dart';

class PromotionFormState extends Equatable {
  const PromotionFormState({
    this.pickedImage,
    this.isBannerRemoved = false,
    this.submitStatus = const ApiState.initial(),
  });

  /// Newly chosen banner, not uploaded yet.
  final XFile? pickedImage;

  /// The user took the saved banner off.
  final bool isBannerRemoved;

  /// Success without data: the ad is paid, but not published yet.
  final ApiState<PromotionModel?> submitStatus;

  PromotionFormState copyWith({
    XFile? pickedImage,
    ApiState<PromotionModel?>? submitStatus,
  }) => PromotionFormState(
    pickedImage: pickedImage ?? this.pickedImage,
    // Picking a new image replaces the removed one.
    isBannerRemoved: pickedImage == null && isBannerRemoved,
    submitStatus: submitStatus ?? this.submitStatus,
  );

  @override
  List<Object?> get props => [pickedImage?.path, isBannerRemoved, submitStatus];
}
