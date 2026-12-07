import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/promotion.repository.dart';
import '../../di/promotion.providers.dart';

/// Suspends or restores the ad [promotionId] and reloads its details and
/// the listings.
class PromotionStatusController extends AsyncNotifier<void> {
  PromotionStatusController(this.promotionId);

  final String promotionId;

  @override
  FutureOr<void> build() {}

  Future<bool> suspend(String reason) =>
      _save((repository) => repository.suspend(promotionId, reason: reason));

  Future<bool> restore() =>
      _save((repository) => repository.restore(promotionId));

  /// Returns whether the change was saved; on failure [state] has the error.
  Future<bool> _save(
    Future<void> Function(PromotionRepository repository) change,
  ) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => asyncHandler(() => change(ref.read(promotionRepositoryProvider))),
    );
    if (state.hasError) return false;
    ref.invalidate(promotionDetailsProvider(promotionId));
    // The ad may have moved to another filter chip.
    ref.invalidate(promotionControllerProvider);
    return true;
  }
}
