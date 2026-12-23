import '../enums/location_view_link_state.enum.dart';

/// What a family tracking link shows (`location_view_info`). [guards] is only
/// filled while the link is active.
class LocationViewInfo {
  const LocationViewInfo({required this.state, this.guards = const []});

  final LocationViewLinkState state;
  final List<ViewedGuard> guards;

  factory LocationViewInfo.fromJson(Map<String, dynamic> json) =>
      LocationViewInfo(
        state: LocationViewLinkState.fromApi(json['state']),
        guards: [
          for (final guard in json['guards'] as List? ?? const [])
            ViewedGuard.fromJson(Map<String, dynamic>.from(guard as Map)),
        ],
      );
}

/// A guard who is sharing. [lat] and [lng] are null until the first position.
class ViewedGuard {
  const ViewedGuard({
    required this.name,
    this.photoUrl,
    this.lat,
    this.lng,
    this.updatedAt,
  });

  final String name;
  final String? photoUrl;
  final double? lat;
  final double? lng;
  final DateTime? updatedAt;

  factory ViewedGuard.fromJson(Map<String, dynamic> json) => ViewedGuard(
    name: json['name'] as String? ?? '',
    photoUrl: json['photo_url'] as String?,
    lat: (json['lat'] as num?)?.toDouble(),
    lng: (json['lng'] as num?)?.toDouble(),
    updatedAt: DateTime.tryParse('${json['updated_at']}'),
  );
}
