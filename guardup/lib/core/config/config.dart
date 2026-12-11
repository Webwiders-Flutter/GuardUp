import '/bootstrap/flavor.dart';
import '/core/config/dev.config.dart';
import '/core/config/prod.config.dart';
import '/core/config/staging.config.dart';

abstract class AppConfig {
  String get appName;
  String get baseUrl;
  String get apiKey;
  String get firebaseVapidKey;
  bool get enableLogging;
  String get googlePlacesApiKey;
  String get stripePublishableKey;

  /// Public web host that serves `/share-location/<token>` (the admin web
  /// build). Override with `WEB_BASE_URL` in `.env`.
  String get webBaseUrl;
}

final class AppEnvironment {
  AppEnvironment._();

  static late final AppConfig config;

  static void init(Flavor flavor) {
    switch (flavor) {
      case Flavor.dev:
        config = DevConfig();
        break;
      case Flavor.staging:
        config = StagingConfig();
        break;
      case Flavor.prod:
        config = ProdConfig();
        break;
    }
  }
}
