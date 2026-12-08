import 'package:freezed_annotation/freezed_annotation.dart';

/// What a transaction paid for; `referenceId` points to that record.
enum TransactionReferenceType {
  @JsonValue('BOOKING')
  booking('BOOKING'),

  @JsonValue('PROMOTION')
  promotion('PROMOTION'),

  @JsonValue('REGISTRATION')
  registration('REGISTRATION'),

  @JsonValue('OTHER')
  other('OTHER');

  final String apiValue;

  const TransactionReferenceType(this.apiValue);
}
