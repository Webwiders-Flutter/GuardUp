import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

/// Semantic transaction type representing funds credited or debited.
enum TransactionType {
  @JsonValue('credit')
  credit('credit'),

  @JsonValue('debit')
  debit('debit');

  final String apiValue;

  const TransactionType(this.apiValue);

  bool get isCredit => this == TransactionType.credit;
  bool get isDebit => this == TransactionType.debit;

  String get prefix => isCredit ? '+' : '-';

  IconData get icon =>
      isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded;
}
