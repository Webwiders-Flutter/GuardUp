import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// Mirrors the `public.withdrawal_status` enum.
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

  /// Parses a `withdrawal_status` value; null for an unknown or missing one.
  static WithdrawalStatus? fromApi(String? value) {
    final normalized = value?.trim().toLowerCase();
    for (final status in WithdrawalStatus.values) {
      if (status.apiValue == normalized) return status;
    }
    return null;
  }

  bool get isPending => this == WithdrawalStatus.pending;

  IconData get icon => switch (this) {
    WithdrawalStatus.pending => Icons.hourglass_top_rounded,
    WithdrawalStatus.completed => Icons.check_circle_outline_rounded,
    WithdrawalStatus.rejected => Icons.cancel_outlined,
  };

  Color color(BuildContext context) => switch (this) {
    WithdrawalStatus.pending => context.colors.warning,
    WithdrawalStatus.completed => context.colors.success,
    WithdrawalStatus.rejected => context.colors.error,
  };
}
