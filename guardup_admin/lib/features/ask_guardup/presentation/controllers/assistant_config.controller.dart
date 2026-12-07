import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/assistant_config.model.dart';
import '../../data/repositories/ask_guardup.repository.dart';
import '../../di/ask_guardup.providers.dart';

/// Gemini setup shown in Admin Settings. Failed writes throw an `ApiException`
/// and keep the current state.
class AssistantConfigController extends AsyncNotifier<AssistantConfig> {
  IAskGuardUpRepository get _repository =>
      ref.read(askGuardUpRepositoryProvider);

  @override
  FutureOr<AssistantConfig> build() => asyncHandler(_repository.getConfig);

  Future<void> save({String? apiKey, String? model}) async {
    final config = await asyncHandler(
      () => _repository.saveConfig(apiKey: apiKey, model: model),
    );
    state = AsyncData(config);
  }

  Future<void> removeApiKey() async {
    final config = await asyncHandler(_repository.removeApiKey);
    state = AsyncData(config);
  }
}
