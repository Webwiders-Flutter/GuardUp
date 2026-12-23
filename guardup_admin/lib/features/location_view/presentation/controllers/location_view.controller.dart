import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/location_view_info.model.dart';
import '../../di/location_view.providers.dart';

class LocationViewState {
  const LocationViewState({this.info, this.failed = false});

  /// Null until the link was read once.
  final LocationViewInfo? info;

  /// The last read failed (offline, server error). With an [info] the page
  /// keeps showing it; the next read is tried anyway.
  final bool failed;
}

/// The family tracking page: reads the link, then again every few seconds
/// until the booking is over or the link stops working.
class LocationViewController extends Notifier<LocationViewState> {
  LocationViewController(this._token);

  final String _token;
  Timer? _next;

  @override
  LocationViewState build() {
    ref.onDispose(() => _next?.cancel());
    Future.microtask(_read);
    return const LocationViewState();
  }

  /// Retry after a failed first read.
  Future<void> retry() {
    state = const LocationViewState();
    return _read();
  }

  /// The next read is only planned after this one, so a slow connection never
  /// has two running.
  Future<void> _read() async {
    _next?.cancel();
    if (!ref.mounted) return;
    try {
      final info = await ref
          .read(locationViewRepositoryProvider)
          .getInfo(_token);
      if (!ref.mounted) return;
      state = LocationViewState(info: info);
    } on Object {
      if (!ref.mounted) return;
      state = LocationViewState(info: state.info, failed: true);
    }
    final info = state.info;
    if (info != null && !info.state.isFinal) {
      _next = Timer(ref.read(locationViewIntervalProvider), _read);
    }
  }
}
