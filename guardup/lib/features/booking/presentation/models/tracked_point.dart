import 'package:latlong2/latlong.dart';

import '/shared/models/geo_point.model.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_location_share.model.dart';

/// Someone shown on the tracking map: a guard (from a location share row) or
/// the customer (their own device).
class TrackedPoint {
  const TrackedPoint({
    required this.id,
    required this.name,
    required this.position,
    required this.isCustomer,
    this.imageUrl,
    this.updatedAt,
  });

  final String id;
  final String name;
  final LatLng position;
  final bool isCustomer;
  final String? imageUrl;

  /// When this position was reported; `null` when unknown.
  final DateTime? updatedAt;

  /// The guards of [booking] that have a position in [shares], plus the
  /// customer when [customerPoint] is known.
  static List<TrackedPoint> collect({
    required BookingModel booking,
    required List<BookingLocationShareModel> shares,
    GeoPoint? customerPoint,
    DateTime? customerUpdatedAt,
  }) {
    final points = <TrackedPoint>[];
    for (final share in shares) {
      final lat = share.lat;
      final lng = share.lng;
      if (lat == null || lng == null) continue;
      final guard = (booking.bodyguards ?? const [])
          .where((g) => g.id == share.bodyguardId)
          .firstOrNull;
      points.add(
        TrackedPoint(
          id: share.bodyguardId,
          name: guard?.name ?? '',
          imageUrl: guard?.profileImageUrl,
          position: LatLng(lat, lng),
          isCustomer: false,
          updatedAt: share.positionUpdatedAt,
        ),
      );
    }
    if (customerPoint != null) {
      points.add(
        TrackedPoint(
          id: 'customer',
          name: booking.customer?.name ?? '',
          imageUrl: booking.customer?.profileImageUrl,
          position: LatLng(customerPoint.latitude, customerPoint.longitude),
          isCustomer: true,
          updatedAt: customerUpdatedAt,
        ),
      );
    }
    return points;
  }
}
