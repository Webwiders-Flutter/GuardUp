import 'package:freezed_annotation/freezed_annotation.dart';

/// Entity type referenced by a transaction (`reference_type`).
enum TransactionReferenceType {
  @JsonValue('booking')
  booking('booking', 'Booking'),

  @JsonValue('promotion')
  promotion('promotion', 'Advertisement / Promotion'),

  @JsonValue('membership')
  membership('membership', 'Membership'),

  @JsonValue('registration')
  registration('registration', 'Registration'),

  @JsonValue('withdrawal')
  withdrawal('withdrawal', 'Withdrawal'),

  @JsonValue('other')
  other('other', 'Other');

  final String apiValue;
  final String label;

  const TransactionReferenceType(this.apiValue, this.label);
}
