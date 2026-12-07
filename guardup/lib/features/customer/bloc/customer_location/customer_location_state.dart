import 'package:equatable/equatable.dart';

import '/core/services/location/location.service.dart';
import '/core/state/api_state.dart';
import '/shared/models/geo_point.model.dart';

/// Where a [CustomerLocation] came from.
enum CustomerLocationSource {
  /// Device location (GPS / fused), permission granted.
  device,

  /// Approximate, from the network (IP); permission refused or GPS off.
  network,
}

/// The signed-in customer's position, used to sort bodyguards by distance.
class CustomerLocation extends Equatable {
  const CustomerLocation({
    required this.point,
    required this.source,
    required this.resolvedAt,
    this.accuracyMeters,
  });

  final GeoPoint point;
  final CustomerLocationSource source;
  final DateTime resolvedAt;
  final double? accuracyMeters;

  @override
  List<Object?> get props => [point, source, resolvedAt, accuracyMeters];
}

class CustomerLocationState extends Equatable {
  const CustomerLocationState({
    this.status = const ApiState.initial(),
    this.access,
  });

  /// Failure = neither the device nor the network gave a position; listings
  /// then load without distances.
  final ApiState<CustomerLocation> status;

  /// Result of the last permission / GPS check (null before the first one).
  /// Lets the UI offer "Turn on GPS" / "Open settings".
  final LocationAccess? access;

  GeoPoint? get point => status.dataOrNull?.point;

  /// Finished (with or without a position): listings can load.
  bool get isSettled => status.isSuccess || status.isFailure;

  CustomerLocationState copyWith({
    ApiState<CustomerLocation>? status,
    LocationAccess? access,
  }) => CustomerLocationState(
    status: status ?? this.status,
    access: access ?? this.access,
  );

  @override
  List<Object?> get props => [status, access];
}
