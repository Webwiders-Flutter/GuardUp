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
  String get googlePlacesApiKey => dotenv.get('GOOGLE_PLACES_API_KEY');

  /// Empty when the key is missing: bootstrap then skips Stripe instead of
  /// failing before the first frame.
  @override
  String get stripePublishableKey =>
      dotenv.maybeGet('STAGING_STRIPE_PUBLISHABLE_KEY') ?? '';

  @override
  String get webBaseUrl =>
      dotenv.maybeGet('WEB_BASE_URL') ?? 'https://guardup-991fd.web.app';
}
