import 'package:flutter_dotenv/flutter_dotenv.dart';

import '/core/config/config.dart';

class StagingConfig implements AppConfig {
  @override
  String get appName => 'GuardUp Admin (Staging)';

  @override
  String get baseUrl => dotenv.get('SUPABASE_URL');

  @override
  String get apiKey => dotenv.get('SUPABASE_PUBLISHABLE_KEY');

  @override
  String get firebaseVapidKey => dotenv.get('FIREBASE_VAPID_KEY');

  @override
  bool get enableLogging => true;

  @override
  String get geminiApiKey =>
      dotenv.maybeGet('GEMINI_API_KEY') ?? '';

  @override
  String get geminiModel =>
      dotenv.maybeGet('GEMINI_MODEL') ?? 'gemini-1.5-flash';
}
