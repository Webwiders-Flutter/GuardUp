import 'dart:async';

import '/core/logger/app_logger.dart';
import '/core/services/location/geolocator_location.service.dart';
import '/gen/app_localizations_en.dart';
import '../repositories/booking.repository.dart';

/// Streams the signed-in guard's position into their approved
/// `booking_location_shares` rows while at least one booking is shared. Stops
/// by itself once the database reports nothing left to update.
///
/// A singleton (not owned by a screen) so tracking continues after the booking
/// screen closes. Callers must have background access first
/// ([GeolocatorLocationService.ensureAlwaysAccess]). Tracking ends when the
/// app process is killed; it is not resumed on the next launch yet.
class LiveLocationTracker {
  LiveLocationTracker({
    required this._location,
    required this._repository,
    this.minWriteInterval = const Duration(seconds: 10),
  });

  final GeolocatorLocationService _location;
  final BookingRepository _repository;

  /// Fixes arriving faster than this are dropped to spare the database.
  final Duration minWriteInterval;

  final Set<String> _bookingIds = {};
  // Cancelled in [stop].
  // ignore: cancel_subscriptions
  StreamSubscription<AppLocation>? _subscription;
  DateTime? _lastWrite;

  bool get isTracking => _subscription != null;

  /// The ongoing notification Android requires while tracking, localized.
  static BackgroundLocationConfig get background {
    final l10n = AppLocalizationsEn();
    return BackgroundLocationConfig(
      notificationTitle: l10n.liveLocationNotificationTitle,
      notificationText: l10n.liveLocationNotificationText,
    );
  }

  /// Starts (or joins) tracking for [bookingId].
  void start({
    required String bookingId,
    required BackgroundLocationConfig background,
  }) {
    _bookingIds.add(bookingId);
    if (_subscription != null) return;

    _lastWrite = null;
    _subscription = _location
        .watchLocation(
          config: LocationRequestConfig.tracking.copyWith(
            background: background,
          ),
        )
        .listen(
          _write,
          onError: (Object error) => AppLogger.w(
            'Live location stream failed',
            tag: 'LiveLocation',
            error: error,
          ),
        );
  }

  /// Stops tracking for [bookingId]; the stream ends with the last booking.
  Future<void> stop(String bookingId) async {
    _bookingIds.remove(bookingId);
    if (_bookingIds.isNotEmpty) return;
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  /// Stops all tracking, whatever the bookings.
  Future<void> stopAll() async {
    _bookingIds.clear();
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
  }

  Future<void> _write(AppLocation fix) async {
    final now = DateTime.now();
    final last = _lastWrite;
    if (last != null && now.difference(last) < minWriteInterval) return;
    _lastWrite = now;
    try {
      final updated = await _repository.pushMyLocation(
        latitude: fix.latitude,
        longitude: fix.longitude,
        accuracy: fix.accuracy,
      );
      // No approved, unexpired share left (paused elsewhere, or the booking
      // ended): stop streaming.
      if (updated == 0) await stopAll();
    } on Object catch (e) {
      AppLogger.w('Live location write failed', tag: 'LiveLocation', error: e);
    }
  }
}
