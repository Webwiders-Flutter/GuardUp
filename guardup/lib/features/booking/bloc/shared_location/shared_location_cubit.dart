import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/services/location/geolocator_location.service.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/enums/shared_location_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../../data/repositories/booking.repository.dart';
import '../../data/services/live_location_tracker.service.dart';

/// Cubit handling the live-location sharing approval flow of one booking.
///
/// Customer: [request]. Provider (guard or company): [approve], [reject],
/// [pause]. A guard's [approve] also checks GPS and background permission,
/// then starts [LiveLocationTracker]; [pause] stops it.
class SharedLocationCubit extends Cubit<ApiState<BookingModel>> {
  SharedLocationCubit(
    this._repository, {
    required this._location,
    required this._tracker,
  }) : super(const ApiState.initial());

  final BookingRepository _repository;
  final GeolocatorLocationService _location;
  final LiveLocationTracker _tracker;

  /// Customer asks to track the guard: `paused` / `rejected` → `pending`.
  Future<void> request(String bookingId) =>
      _update(bookingId, SharedLocationStatus.pending);

  /// Approves the request.
  ///
  /// Pass [guardUserId] when the signed-in guard approves: location access
  /// (GPS on, "always" permission) is checked and requested first, the status
  /// only becomes `approved` when it is ready, and the guard's position then
  /// starts streaming to the database. A refusal emits a failure whose
  /// [ApiException.type] says what to fix (see [openLocationSettings] and
  /// [openAppSettings]) and leaves the booking `pending`.
  Future<void> approve(String bookingId, {String? guardUserId}) async {
    if (guardUserId != null) {
      emit(const ApiState.loading());
      try {
        await asyncHandler(_location.ensureAlwaysAccess);
      } on ApiException catch (e) {
        if (!isClosed) emit(ApiState.failure(e.message, error: e));
        return;
      }
    }
    await _update(
      bookingId,
      SharedLocationStatus.approved,
      onSaved: guardUserId == null
          ? null
          : () => _tracker.start(
              bookingId: bookingId,
              background: LiveLocationTracker.background,
            ),
    );
  }

  /// Rejects the request; [reason] is required.
  Future<void> reject(String bookingId, {required String reason}) =>
      _update(bookingId, SharedLocationStatus.rejected, reason: reason);

  /// Pauses sharing and stops streaming this booking's guard position.
  Future<void> pause(String bookingId) => _update(
    bookingId,
    SharedLocationStatus.paused,
    onSaved: () => _tracker.stop(bookingId),
  );

  /// Opens the device GPS settings (after a `serviceDisabled` failure).
  Future<bool> openLocationSettings() => _location.openLocationSettings();

  /// Opens the app permission settings (after a permission failure).
  Future<bool> openAppSettings() => _location.openAppSettings();

  Future<void> _update(
    String bookingId,
    SharedLocationStatus status, {
    String? reason,
    void Function()? onSaved,
  }) async {
    emit(const ApiState.loading());
    try {
      final updated = await asyncHandler(
        () => _repository.updateSharedLocationStatus(
          bookingId: bookingId,
          status: status,
          reason: reason,
        ),
      );
      onSaved?.call();
      if (!isClosed) emit(ApiState.success(updated));
    } on ApiException catch (e) {
      if (!isClosed) emit(ApiState.failure(e.message, error: e));
    }
  }
}
