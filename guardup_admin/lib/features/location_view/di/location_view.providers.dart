import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/providers/supabase/supabase.provider.dart';
import '../data/repositories/location_view.repository.dart';
import '../presentation/controllers/location_view.controller.dart';

final locationViewRepositoryProvider = Provider<LocationViewRepository>(
  (ref) => LocationViewRepository(ref.watch(supabaseClientProvider)),
);

/// Pause between two reads of the positions. The guard's phone sends one at
/// most every 10 s, the share-location page every 5 s.
final locationViewIntervalProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 8),
);

/// One controller per link token.
final locationViewControllerProvider = NotifierProvider.autoDispose
    .family<LocationViewController, LocationViewState, String>(
      LocationViewController.new,
    );
