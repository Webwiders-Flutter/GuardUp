import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// Lifecycle status of a transaction in `public.transactions`.
enum TransactionStatus {
  @JsonValue('completed')
  completed('completed', 'Completed'),

  @JsonValue('pending')
  pending('pending', 'Pending'),

  @JsonValue('failed')
  failed('failed', 'Failed'),

  @JsonValue('refunded')
  refunded('refunded', 'Refunded'),

  /// A withdrawal that was rejected.
  @JsonValue('rejected')
  rejected('rejected', 'Rejected');

  final String apiValue;
  final String label;

  const TransactionStatus(this.apiValue, this.label);

  static TransactionStatus? fromApi(String? value) {
    final normalized = value?.trim().toLowerCase();
    for (final status in TransactionStatus.values) {
      if (status.apiValue == normalized) return status;
    }
    return null;
  }

  Color color(BuildContext context) {
    switch (this) {
      case TransactionStatus.completed:
        return context.colors.success;
      case TransactionStatus.pending:
        return context.colors.warning;
      case TransactionStatus.failed:
      case TransactionStatus.rejected:
        return context.colors.error;
      case TransactionStatus.refunded:
        return context.colors.info;
    }
  }
}
