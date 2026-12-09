import 'package:freezed_annotation/freezed_annotation.dart';

/// Approval state of live location sharing on a booking
/// (`public.shared_location_status`).
enum SharedLocationStatus {
  @JsonValue('paused')
  paused('paused'),

  @JsonValue('pending')
  pending('pending'),

  @JsonValue('rejected')
  rejected('rejected'),

  @JsonValue('approved')
  approved('approved');

  final String apiValue;

  const SharedLocationStatus(this.apiValue);

  bool get isPaused => this == SharedLocationStatus.paused;
  bool get isPending => this == SharedLocationStatus.pending;
  bool get isRejected => this == SharedLocationStatus.rejected;
  bool get isApproved => this == SharedLocationStatus.approved;
}
