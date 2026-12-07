import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/providers/supabase/supabase.provider.dart';
import '../data/models/assistant_config.model.dart';
import '../data/models/chat_message.model.dart';
import '../data/repositories/ask_guardup.repository.dart';
import '../presentation/controllers/ask_guardup.controller.dart';
import '../presentation/controllers/assistant_config.controller.dart';

final askGuardUpRepositoryProvider = Provider<IAskGuardUpRepository>(
  (ref) => AskGuardUpRepository(ref.watch(supabaseClientProvider)),
);

/// Auto-disposed so the chat does not outlive the admin shell (sign-out).
final askGuardUpControllerProvider =
    NotifierProvider.autoDispose<AskGuardUpController, List<ChatMessage>>(
      AskGuardUpController.new,
    );

final assistantConfigControllerProvider =
    AsyncNotifierProvider.autoDispose<
      AssistantConfigController,
      AssistantConfig
    >(AssistantConfigController.new);
