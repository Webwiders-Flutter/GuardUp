import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// Where a withdrawal request is (`public.withdrawal_status`).
enum WithdrawalStatus {
  @JsonValue('pending')
  pending('pending', 'Pending'),

  @JsonValue('completed')
  completed('completed', 'Completed'),

  @JsonValue('rejected')
  rejected('rejected', 'Rejected');

  final String apiValue;
  final String label;

  const WithdrawalStatus(this.apiValue, this.label);

  bool get isPending => this == WithdrawalStatus.pending;
  bool get isRejected => this == WithdrawalStatus.rejected;

  Color color(BuildContext context) => switch (this) {
    WithdrawalStatus.pending => context.colors.primary,
    WithdrawalStatus.completed => context.colors.success,
    WithdrawalStatus.rejected => context.colors.error,
  };
}
