import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/error/location_error.dart';
import '/core/logger/app_logger.dart';
import '/core/services/location/geolocator_location.service.dart';
import '/core/services/location/network_location.service.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/shared/models/geo_point.model.dart';
import 'device_location_state.dart';

export 'device_location_state.dart';

/// The signed-in customer's position, shared app-wide (bodyguard distances).
///
/// [resolve] asks for location permission (system dialog the first time) and
/// reads the device position. When permission is refused, GPS is off or no
/// fix arrives in time, it falls back to the approximate network (IP)
/// position. It fails only when both are unavailable.
class DeviceLocationCubit extends Cubit<DeviceLocationState> {
  DeviceLocationCubit({
    required this._location,
    required this._network,
    this.maxAge = const Duration(minutes: 15),
  }) : super(const DeviceLocationState());

  final GeolocatorLocationService _location;
  final NetworkLocationService _network;

  /// A resolved position older than this is resolved again by [resolve].
  final Duration maxAge;

  static const _tag = 'DeviceLocation';

  /// One fix within 10 s; ~100 m is plenty for sorting by distance.
  static const _fixConfig = LocationRequestConfig(
    accuracy: LocationAccuracyLevel.medium,
    timeLimit: Duration(seconds: 10),
  );

  /// Resolves the position unless one is loading or still fresh
  /// (pass [force] to always resolve again, e.g. after returning from
  /// settings).
  Future<void> resolve({bool force = false}) async {
    final current = state.status;
    if (current.isLoading) return;
    final resolvedAt = current.dataOrNull?.resolvedAt;
    if (!force &&
        resolvedAt != null &&
        DateTime.now().difference(resolvedAt) < maxAge) {
      return;
    }

    emit(
      state.copyWith(
        status: ApiState.loading(previousData: current.dataOrNull),
      ),
    );

    final access = await _checkAccess();
    final device = access != null && access.isGranted
        ? await _deviceLocation()
        : null;
    final found = device ?? await _networkLocation();

    if (found == null) {
      final error = apiExceptionFromLocation(
        const LocationException(LocationFailure.unavailable),
      );
      emit(
        DeviceLocationState(
          access: access ?? state.access,
          status: ApiState.failure(error.message, error: error),
        ),
      );
      return;
    }
    emit(
      DeviceLocationState(
        access: access ?? state.access,
        status: ApiState.success(found),
      ),
    );
  }

  Future<LocationAccess?> _checkAccess() async {
    try {
      return await asyncHandler(_location.ensureAccess);
    } on ApiException catch (e) {
      AppLogger.w('Location access check failed: ${e.message}', tag: _tag);
      return null;
    }
  }

  Future<DeviceLocation?> _deviceLocation() async {
    try {
      final fix = await asyncHandler(
        () => _location.getBestLocation(
          maxAge: const Duration(minutes: 10),
          config: _fixConfig,
        ),
      );
      return _toDeviceLocation(fix, DeviceLocationSource.device);
    } on ApiException catch (e) {
      // GPS timeout / unavailable: the network position still works.
      AppLogger.w('Device location failed: ${e.message}', tag: _tag);
      return null;
    }
  }

  Future<DeviceLocation?> _networkLocation() async {
    final fix = await _network.locate();
    return fix == null
        ? null
        : _toDeviceLocation(fix, DeviceLocationSource.network);
  }

  static DeviceLocation _toDeviceLocation(
    AppLocation fix,
    DeviceLocationSource source,
  ) => DeviceLocation(
    point: GeoPoint(fix.latitude, fix.longitude),
    source: source,
    resolvedAt: DateTime.now(),
    accuracyMeters: fix.accuracy,
  );
}
