import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// Credit / debit direction of a transaction.
enum TransactionType {
  @JsonValue('credit')
  credit('credit', 'Credit'),

  @JsonValue('debit')
  debit('debit', 'Debit');

  final String apiValue;
  final String label;

  const TransactionType(this.apiValue, this.label);

  bool get isCredit => this == TransactionType.credit;
  bool get isDebit => this == TransactionType.debit;

  Color color(BuildContext context) =>
      isCredit ? context.colors.success : context.colors.error;
}
