import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/services/file_storage/file_storage.service.dart';

import '../bloc/chat/chat_cubit.dart';
import '../bloc/conversations/conversations_bloc.dart';
import '../bloc/unread_count/unread_message_count_cubit.dart';
import '../data/repositories/conversation.repository.dart';
import '../data/repositories/message.repository.dart';

void registerChatDependencies(GetIt sl) {
  sl.registerLazySingleton<ConversationRepository>(
    () => ConversationRepository(sl<SupabaseClient>()),
  );
  sl.registerLazySingleton<MessageRepository>(
    () => MessageRepository(sl<SupabaseClient>(), sl<FileStorageService>()),
  );
  sl.registerLazySingleton<UnreadMessageCountCubit>(
    () => UnreadMessageCountCubit(sl<ConversationRepository>()),
  );
  sl.registerFactory<ConversationsBloc>(
    () => ConversationsBloc(sl<ConversationRepository>()),
  );
  // The parameter is the signed-in user's id.
  sl.registerFactoryParam<ChatCubit, String, void>(
    (userId, _) => ChatCubit(
      conversations: sl<ConversationRepository>(),
      messages: sl<MessageRepository>(),
      userId: userId,
    ),
  );
}
