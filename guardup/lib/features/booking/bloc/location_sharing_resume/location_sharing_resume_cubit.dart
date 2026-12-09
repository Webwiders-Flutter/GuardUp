import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/logger/app_logger.dart';
import '/core/services/location/geolocator_location.service.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/booking.repository.dart';
import '../../data/services/live_location_tracker.service.dart';

enum LocationResumePhase {
  /// Nothing is being shared, or nothing was checked yet.
  idle,

  /// Sharing is approved and the position is being streamed.
  active,

  /// Sharing is approved but location access is missing: ask the guard.
  accessNeeded,

  /// Access can only be fixed in the device settings (GPS off, or "always"
  /// not granted): open them, then call [LocationSharingResumeCubit.recheck].
  settingsNeeded,

  /// Access was refused, so sharing was paused on every booking.
  stopped,
}

class LocationResumeState extends Equatable {
  const LocationResumeState(this.phase, {this.error});

  final LocationResumePhase phase;

  /// What is missing, for [LocationResumePhase.settingsNeeded].
  final ApiException? error;

  @override
  List<Object?> get props => [phase, error?.type, error?.message];
}

/// Keeps a guard's approved live location sharing running after an app restart.
///
/// [check] finds the guard's confirmed, uncompleted bookings with approved
/// sharing. Without any, nothing happens. With location access ready it starts
/// [LiveLocationTracker]. Without it, the screen asks the guard
/// ([LocationResumePhase.accessNeeded]); a refusal calls [stopSharing], which
/// pauses sharing on every booking through `stop_my_location_sharing`.
class LocationSharingResumeCubit extends Cubit<LocationResumeState> {
  LocationSharingResumeCubit(
    this._repository, {
    required this._location,
    required this._tracker,
    required this._getUserId,
  }) : super(const LocationResumeState(LocationResumePhase.idle));

  final BookingRepository _repository;
  final GeolocatorLocationService _location;
  final LiveLocationTracker _tracker;
  final String? Function() _getUserId;

  List<String> _bookingIds = const [];
  bool _busy = false;

  /// Looks for approved sharing and resumes it, or asks for access.
  Future<void> check() async {
    final userId = _getUserId();
    if (_busy || userId == null) return;
    _busy = true;
    try {
      _bookingIds = await asyncHandler(_repository.getMySharingBookingIds);
      if (_bookingIds.isEmpty) {
        _emit(const LocationResumeState(LocationResumePhase.idle));
        return;
      }
      final access = await _location.checkAccess();
      if (access == LocationAccess.grantedAlways) {
        _start(userId);
      } else {
        _emit(const LocationResumeState(LocationResumePhase.accessNeeded));
      }
    } on ApiException catch (e) {
      // Offline or a server error must not stop a share that is still valid.
      AppLogger.w('Resume check failed', tag: 'LiveLocation', error: e);
    } finally {
      _busy = false;
    }
  }

  /// The guard agreed: ask for the missing access.
  Future<void> allow() async {
    final userId = _getUserId();
    if (userId == null) return;
    try {
      await asyncHandler(_location.ensureAlwaysAccess);
      _start(userId);
    } on ApiException catch (e) {
      if (e.type == ApiErrorType.permissionDenied) {
        await stopSharing();
      } else {
        _emit(
          LocationResumeState(LocationResumePhase.settingsNeeded, error: e),
        );
      }
    }
  }

  /// After the guard came back from the settings: resume if access is now
  /// complete, otherwise stop sharing.
  Future<void> recheck() async {
    final userId = _getUserId();
    if (userId == null) return;
    final access = await _location.checkAccess();
    if (access == LocationAccess.grantedAlways) {
      _start(userId);
    } else {
      await stopSharing();
    }
  }

  /// Pauses sharing on all of the guard's approved bookings and stops tracking.
  Future<void> stopSharing() async {
    await _tracker.stopAll();
    try {
      await asyncHandler(_repository.stopMyLocationSharing);
    } on ApiException catch (e) {
      AppLogger.w('Stopping sharing failed', tag: 'LiveLocation', error: e);
    }
    _emit(const LocationResumeState(LocationResumePhase.stopped));
  }

  /// Opens the settings that fix [LocationResumePhase.settingsNeeded].
  Future<bool> openSettings() {
    final type = state.error?.type;
    return type == ApiErrorType.serviceDisabled
        ? _location.openLocationSettings()
        : _location.openAppSettings();
  }

  void _start(String userId) {
    for (final id in _bookingIds) {
      _tracker.start(bookingId: id, background: LiveLocationTracker.background);
    }
    _emit(const LocationResumeState(LocationResumePhase.active));
  }

  void _emit(LocationResumeState next) {
    if (!isClosed) emit(next);
  }
}
