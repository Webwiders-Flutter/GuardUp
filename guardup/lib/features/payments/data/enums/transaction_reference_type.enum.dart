import 'package:freezed_annotation/freezed_annotation.dart';

/// What a transaction paid for; `referenceId` points to that record.
enum TransactionReferenceType {
  @JsonValue('booking')
  booking('booking'),

  @JsonValue('promotion')
  promotion('promotion'),

  @JsonValue('membership')
  membership('membership'),

  @JsonValue('registration')
  registration('registration'),

  @JsonValue('other')
  other('other');

  final String apiValue;

  const TransactionReferenceType(this.apiValue);
}
