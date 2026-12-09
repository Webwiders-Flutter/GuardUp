import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/providers/supabase/supabase.provider.dart';
import '/core/services/location/browser_location.service.dart';
import '../data/repositories/location_share.repository.dart';
import '../presentation/controllers/location_share.controller.dart';

final locationShareRepositoryProvider = Provider<LocationShareRepository>(
  (ref) => LocationShareRepository(ref.watch(supabaseClientProvider)),
);

final browserLocationServiceProvider = Provider<BrowserLocationService>(
  (ref) => const BrowserLocationService(),
);

/// Fixes closer together than this are not sent.
final locationShareIntervalProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 5),
);

/// One controller per link token.
final locationShareControllerProvider = NotifierProvider.autoDispose
    .family<LocationShareController, LocationShareState, String>(
      LocationShareController.new,
    );
