import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/services/location/browser_location.service.dart';
import '../../data/enums/location_share_link_state.enum.dart';
import '../../data/models/location_share_info.model.dart';
import '../../di/location_share.providers.dart';

enum LocationSharePhase {
  loading,

  /// Unknown or replaced link.
  invalid,

  /// Paused, ended or cancelled.
  ended,

  /// The link works; waiting for the guard to tap Start.
  ready,

  /// The browser permission prompt is open.
  requesting,

  sharing,
  permissionDenied,
  serviceDisabled,

  /// The link could not be read (offline, server error).
  failed,
}

class LocationShareState {
  const LocationShareState({
    this.phase = LocationSharePhase.loading,
    this.info,
    this.lastSentAt,
    this.sendFailing = false,
  });

  final LocationSharePhase phase;
  final LocationShareInfo? info;
  final DateTime? lastSentAt;

  /// The last attempt to send a position failed (offline); it keeps trying.
  final bool sendFailing;

  LocationShareState copyWith({
    LocationSharePhase? phase,
    LocationShareInfo? info,
    DateTime? lastSentAt,
    bool? sendFailing,
  }) => LocationShareState(
    phase: phase ?? this.phase,
    info: info ?? this.info,
    lastSentAt: lastSentAt ?? this.lastSentAt,
    sendFailing: sendFailing ?? this.sendFailing,
  );
}

/// The share-location page: reads the link, asks for location access when the
/// guard taps Start, then sends a position every few seconds until the server
/// says sharing ended (paused, expired, cancelled) or the guard stops.
class LocationShareController extends Notifier<LocationShareState> {
  LocationShareController(this._token);

  final String _token;

  late final BrowserLocationService _location;
  StreamSubscription<LocationFix>? _subscription;
  DateTime? _lastAttempt;

  @override
  LocationShareState build() {
    _location = ref.read(browserLocationServiceProvider);
    ref.onDispose(_release);
    Future.microtask(load);
    return const LocationShareState();
  }

  Future<void> load() async {
    state = const LocationShareState();
    try {
      final info = await ref
          .read(locationShareRepositoryProvider)
          .getInfo(_token);
      state = LocationShareState(
        info: info,
        phase: switch (info.state) {
          LocationShareLinkState.active => LocationSharePhase.ready,
          LocationShareLinkState.ended => LocationSharePhase.ended,
          LocationShareLinkState.invalid => LocationSharePhase.invalid,
        },
      );
    } on Object {
      state = const LocationShareState(phase: LocationSharePhase.failed);
    }
  }

  /// The guard tapped Start sharing.
  Future<void> start() async {
    if (state.phase == LocationSharePhase.sharing ||
        state.phase == LocationSharePhase.requesting) {
      return;
    }
    final location = _location;
    state = state.copyWith(phase: LocationSharePhase.requesting);

    final access = await location.ensureAccess();
    switch (access) {
      case LocationAccess.granted:
        break;
      case LocationAccess.serviceDisabled:
        state = state.copyWith(phase: LocationSharePhase.serviceDisabled);
        return;
      case LocationAccess.denied:
      case LocationAccess.deniedForever:
        state = state.copyWith(phase: LocationSharePhase.permissionDenied);
        return;
    }

    await location.keepScreenOn(true);
    _lastAttempt = null;
    state = state.copyWith(phase: LocationSharePhase.sharing);
    _subscription = location.watch().listen(
      _send,
      onError: (Object _) {
        // Position lost (GPS off, permission revoked): ask again on Start.
        _release();
        state = state.copyWith(phase: LocationSharePhase.serviceDisabled);
      },
    );
  }

  /// The guard tapped Stop. The link keeps working: Start resumes it.
  Future<void> stop() async {
    await _release();
    state = state.copyWith(phase: LocationSharePhase.ready);
  }

  Future<void> _send(LocationFix fix) async {
    final now = DateTime.now();
    final last = _lastAttempt;
    if (last != null &&
        now.difference(last) < ref.read(locationShareIntervalProvider)) {
      return;
    }
    _lastAttempt = now;

    try {
      final active = await ref
          .read(locationShareRepositoryProvider)
          .pushLocation(
            token: _token,
            latitude: fix.latitude,
            longitude: fix.longitude,
            accuracy: fix.accuracy,
          );
      if (state.phase != LocationSharePhase.sharing) return;
      if (active == 0) {
        await _release();
        state = state.copyWith(phase: LocationSharePhase.ended);
      } else {
        state = state.copyWith(lastSentAt: now, sendFailing: false);
      }
    } on Object {
      if (state.phase == LocationSharePhase.sharing) {
        state = state.copyWith(sendFailing: true);
      }
    }
  }

  Future<void> _release() async {
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    await _location.keepScreenOn(false);
  }
}
