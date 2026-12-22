import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// Semantic operational status of a financial transaction.
enum TransactionStatus {
  @JsonValue('completed')
  completed('completed', 'Completed'),

  @JsonValue('pending')
  pending('pending', 'Pending'),

  @JsonValue('failed')
  failed('failed', 'Failed'),

  @JsonValue('refunded')
  refunded('refunded', 'Refunded'),

  /// A withdrawal the admin rejected.
  @JsonValue('rejected')
  rejected('rejected', 'Rejected');

  final String apiValue;
  final String label;

  const TransactionStatus(this.apiValue, this.label);

  bool get isCompleted => this == TransactionStatus.completed;
  bool get isPending => this == TransactionStatus.pending;
  bool get isFailed => this == TransactionStatus.failed;
  bool get isRefunded => this == TransactionStatus.refunded;
  bool get isRejected => this == TransactionStatus.rejected;

  Color color(BuildContext context) {
    switch (this) {
      case TransactionStatus.completed:
        return context.colors.success;
      case TransactionStatus.pending:
        return context.colors.primary;
      case TransactionStatus.failed:
      case TransactionStatus.rejected:
        return context.colors.error;
      case TransactionStatus.refunded:
        return context.colors.info;
    }
  }

  Color backgroundColor(BuildContext context) {
    switch (this) {
      case TransactionStatus.completed:
        return context.colors.success.withValues(alpha: 0.15);
      case TransactionStatus.pending:
        return context.colors.primary.withValues(alpha: 0.15);
      case TransactionStatus.failed:
      case TransactionStatus.rejected:
        return context.colors.error.withValues(alpha: 0.15);
      case TransactionStatus.refunded:
        return context.colors.info.withValues(alpha: 0.15);
    }
  }

  Color borderColor(BuildContext context) {
    switch (this) {
      case TransactionStatus.completed:
        return context.colors.success.withValues(alpha: 0.4);
      case TransactionStatus.pending:
        return context.colors.primary.withValues(alpha: 0.4);
      case TransactionStatus.failed:
      case TransactionStatus.rejected:
        return context.colors.error.withValues(alpha: 0.4);
      case TransactionStatus.refunded:
        return context.colors.info.withValues(alpha: 0.4);
    }
  }
}
