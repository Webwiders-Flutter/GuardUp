import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/api_endpoints.dart';
import '/core/constants/api/database_functions.dart';
import '/core/constants/api/json_keys.dart';
import '../models/ask_request.model.dart';
import '../models/assistant_config.model.dart';
import '../models/assistant_reply.model.dart';

/// Ask GuardUp questions and its Gemini setup. Chats are never stored.
abstract interface class IAskGuardUpRepository {
  Future<AssistantReply> ask(AskRequest request);

  Future<AssistantConfig> getConfig();

  /// A blank [apiKey] or [model] keeps the saved value.
  Future<AssistantConfig> saveConfig({String? apiKey, String? model});

  Future<AssistantConfig> removeApiKey();
}

final class AskGuardUpRepository implements IAskGuardUpRepository {
  const AskGuardUpRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<AssistantReply> ask(AskRequest request) async {
    final response = await _client.functions.invoke(
      ApiEndpoints.askGuardUp,
      body: request.toJson(),
    );
    return AssistantReply.fromJson(response.data as Map<String, dynamic>);
  }

  @override
  Future<AssistantConfig> getConfig() =>
      _config(DatabaseFunctions.getAssistantConfig);

  @override
  Future<AssistantConfig> saveConfig({String? apiKey, String? model}) =>
      _config(DatabaseFunctions.saveAssistantConfig, {
        JsonKeys.pApiKey: apiKey?.trim(),
        JsonKeys.pModel: model?.trim(),
      });

  @override
  Future<AssistantConfig> removeApiKey() =>
      _config(DatabaseFunctions.removeAssistantApiKey);

  Future<AssistantConfig> _config(
    String function, [
    Map<String, dynamic>? params,
  ]) async {
    final data = await _client.rpc(function, params: params);
    return AssistantConfig.fromJson(data as Map<String, dynamic>);
  }
}
