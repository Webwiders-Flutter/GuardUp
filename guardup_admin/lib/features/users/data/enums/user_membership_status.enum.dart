import 'package:freezed_annotation/freezed_annotation.dart';

/// Mirrors `public.user_membership_status`.
enum UserMembershipStatus {
  /// Usable while it is within its start and end dates.
  @JsonValue('paid')
  paid('paid'),

  /// Replaced by a higher plan.
  @JsonValue('upgraded')
  upgraded('upgraded'),

  @JsonValue('refunded')
  refunded('refunded');

  final String apiValue;

  const UserMembershipStatus(this.apiValue);
}
