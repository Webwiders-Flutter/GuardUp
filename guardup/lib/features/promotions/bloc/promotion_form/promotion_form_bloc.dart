import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '/core/constants/api/storage_buckets.dart';
import '/core/constants/app_durations.dart';
import '/core/error/api_exception.dart';
import '/core/logger/app_logger.dart';
import '/core/services/file_storage/file_storage.service.dart';
import '/core/services/file_storage/models/file_upload_request.model.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/core/utils/callback/wait_for_record.dart';
import '/features/payments/data/models/payment_request.model.dart';
import '/features/payments/data/services/payment.service.dart';
import '../../data/models/promotion.model.dart';
import '../../data/models/promotion_request.model.dart';
import '../../data/repositories/promotion.repository.dart';
import 'promotion_form_event.dart';
import 'promotion_form_state.dart';

export 'promotion_form_event.dart';
export 'promotion_form_state.dart';

/// Creates a new ad, or edits [promotion]: uploads the banner, then saves the
/// row. While ads have a fee, a new one is paid for instead and the payment
/// webhook publishes it. A new ad can start from [repostOf], reusing its banner.
class PromotionFormBloc extends Bloc<PromotionFormEvent, PromotionFormState> {
  PromotionFormBloc({
    required this.repository,
    required this.fileStorageService,
    required this.paymentService,
    required this.companyId,
    required this.getCurrentUserId,
    required this.getAdFee,
    this.promotion,
    this.repostOf,
    this.pollInterval = AppDurations.poll,
  }) : super(const PromotionFormState()) {
    on<PromotionFormImagePicked>(
      (event, emit) => emit(state.copyWith(pickedImage: event.image)),
    );
    on<PromotionFormImageRemoved>(
      (event, emit) => emit(
        PromotionFormState(
          isBannerRemoved: true,
          submitStatus: state.submitStatus,
        ),
      ),
    );
    on<PromotionFormSubmitted>(_onSubmitted, transformer: droppable());
  }

  final PromotionRepository repository;
  final FileStorageService fileStorageService;
  final PaymentService paymentService;
  final String companyId;
  final String? Function() getCurrentUserId;
  final double Function() getAdFee;

  /// The ad being edited; `null` when creating.
  final PromotionModel? promotion;

  /// The old ad a new one is copied from.
  final PromotionModel? repostOf;

  /// Time between two looks for the ad the webhook publishes.
  final Duration pollInterval;

  Future<void> _onSubmitted(
    PromotionFormSubmitted event,
    Emitter<PromotionFormState> emit,
  ) async {
    final userId = getCurrentUserId();
    if (userId == null || userId.isEmpty) {
      emit(
        state.copyWith(
          submitStatus: const ApiState.failure(
            'Your session has expired. Please sign in again.',
          ),
        ),
      );
      return;
    }

    final image = state.pickedImage;
    final currentUrl = state.isBannerRemoved
        ? null
        : promotion?.bannerUrl ?? repostOf?.bannerUrl;

    emit(state.copyWith(submitStatus: const ApiState.loading()));

    String? uploadedUrl;
    try {
      if (image != null) {
        uploadedUrl = await _upload(userId, image);
      }
      final isNew = promotion == null;
      final request = PromotionRequest(
        title: event.title,
        description: event.description,
        bannerUrl: uploadedUrl ?? currentUrl,
        companyId: isNew ? companyId : null,
        startDate: isNew ? event.startDate : null,
        endDate: isNew ? event.endDate : null,
      );
      if (isNew && getAdFee() > 0) {
        final paymentResult = await asyncHandler(
          () => paymentService.pay(PromotionPayment(request)),
        );
        if (paymentResult.cancelled) {
          if (uploadedUrl != null) await _discard(uploadedUrl);
          emit(state.copyWith(submitStatus: const ApiState.initial()));
          return;
        }
        final promotionId = paymentResult.promotionId;
        final published = promotionId == null
            ? null
            : await waitForRecord(
                () => repository.findById(promotionId),
                interval: pollInterval,
              );
        emit(state.copyWith(submitStatus: ApiState.success(published)));
        return;
      }
      final saved = await asyncHandler(
        () => repository.createOrUpdate(request, id: promotion?.id),
      );
      final replacedUrl = promotion?.bannerUrl;
      final isReplaced = uploadedUrl != null || currentUrl == null;
      if (isReplaced && replacedUrl != null) {
        await _discard(replacedUrl);
      }
      emit(state.copyWith(submitStatus: ApiState.success(saved)));
    } on ApiException catch (e) {
      if (uploadedUrl != null) await _discard(uploadedUrl);
      emit(state.copyWith(submitStatus: ApiState.failure(e.message, error: e)));
    }
  }

  Future<String> _upload(String userId, XFile image) {
    final name = image.name;
    final extension = name.contains('.') ? name.split('.').last : 'jpg';
    return asyncHandler(
      () => fileStorageService.uploadSingleFile(
        FileUploadRequest.fromXFile(
          bucket: StorageBuckets.promotions,
          path:
              '$userId/banner_${DateTime.now().millisecondsSinceEpoch}.$extension',
          xFile: image,
        ),
      ),
    );
  }

  /// Removes a banner unless another ad still uses it. A failure only leaves an unused file,
  /// so it is logged and the save result stands.
  Future<void> _discard(String url) async {
    try {
      if (await asyncHandler(() => repository.isBannerInUse(url))) return;
      await asyncHandler(() => fileStorageService.deleteFileFromUrl(url));
    } on ApiException catch (e) {
      AppLogger.w('Unused banner not deleted: $url', error: e);
    }
  }
}
