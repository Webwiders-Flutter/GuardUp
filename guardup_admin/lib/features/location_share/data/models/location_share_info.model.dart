import '../enums/location_share_link_state.enum.dart';

/// What a share-location link says about itself (`location_share_info`).
/// Only [state] is set unless the link is active.
class LocationShareInfo {
  const LocationShareInfo({
    required this.state,
    this.bookingNumber,
    this.guardName,
    this.companyName,
    this.expiresAt,
  });

  final LocationShareLinkState state;
  final String? bookingNumber;
  final String? guardName;
  final String? companyName;

  /// End of the booking's last slot; sharing stops by itself then.
  final DateTime? expiresAt;

  factory LocationShareInfo.fromJson(Map<String, dynamic> json) =>
      LocationShareInfo(
        state: LocationShareLinkState.fromApi(json['state']),
        bookingNumber: json['booking_number'] as String?,
        guardName: json['guard_name'] as String?,
        companyName: json['company_name'] as String?,
        expiresAt: DateTime.tryParse('${json['expires_at']}'),
      );
}
