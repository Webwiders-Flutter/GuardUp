import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'config.dart';

final class DevConfig implements AppConfig {
  @override
  String get appName => 'GuardUp (Dev)';

  @override
  String get baseUrl => dotenv.get('DEV_SUPABASE_URL');

  @override
  String get apiKey => dotenv.get('DEV_SUPABASE_PUBLISHABLE_KEY');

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
      dotenv.maybeGet('DEV_STRIPE_PUBLISHABLE_KEY') ?? '';

  @override
  String get webBaseUrl =>
      dotenv.maybeGet('WEB_BASE_URL') ?? 'https://guardup-991fd.web.app';
}
