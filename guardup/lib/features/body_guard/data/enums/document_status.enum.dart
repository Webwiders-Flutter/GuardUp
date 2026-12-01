import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// Verification status for uploaded bodyguard documents and credentials.
enum DocumentStatus {
  @JsonValue('PENDING')
  pending('PENDING', 'Pending'),

  @JsonValue('REJECTED')
  rejected('REJECTED', 'Rejected'),

  @JsonValue('APPROVED')
  approved('APPROVED', 'Verified'),

  @JsonValue('RESUBMITTED')
  resubmitted('RESUBMITTED', 'Resubmitted'),

  @JsonValue('RESUBMIT_REJECTED')
  resubmitRejected('RESUBMIT_REJECTED', 'Resubmit Rejected');

  final String apiValue;
  final String label;

  const DocumentStatus(this.apiValue, this.label);

  bool get isApproved => this == DocumentStatus.approved;
  bool get isPending => this == DocumentStatus.pending;
  bool get isRejected => this == DocumentStatus.rejected;
  bool get isResubmitted => this == DocumentStatus.resubmitted;
  bool get isResubmitRejected => this == DocumentStatus.resubmitRejected;

  Color badgeColor(BuildContext context) {
    switch (this) {
      case DocumentStatus.approved:
        return context.colors.success;
      case DocumentStatus.pending:
      case DocumentStatus.resubmitted:
        return context.colors.primary;
      case DocumentStatus.rejected:
      case DocumentStatus.resubmitRejected:
        return context.colors.error;
    }
  }

  Color badgeBackgroundColor(BuildContext context) {
    switch (this) {
      case DocumentStatus.approved:
        return context.colors.success.withValues(alpha: 0.12);
      case DocumentStatus.pending:
      case DocumentStatus.resubmitted:
        return context.colors.primary.withValues(alpha: 0.12);
      case DocumentStatus.rejected:
      case DocumentStatus.resubmitRejected:
        return context.colors.error.withValues(alpha: 0.12);
    }
  }

  Color badgeBorderColor(BuildContext context) {
    switch (this) {
      case DocumentStatus.approved:
        return context.colors.success.withValues(alpha: 0.35);
      case DocumentStatus.pending:
      case DocumentStatus.resubmitted:
        return context.colors.primary.withValues(alpha: 0.35);
      case DocumentStatus.rejected:
      case DocumentStatus.resubmitRejected:
        return context.colors.error.withValues(alpha: 0.35);
    }
  }

  IconData get icon {
    switch (this) {
      case DocumentStatus.approved:
        return Icons.check_circle_rounded;
      case DocumentStatus.pending:
        return Icons.hourglass_top_rounded;
      case DocumentStatus.resubmitted:
        return Icons.upload_file_rounded;
      case DocumentStatus.rejected:
      case DocumentStatus.resubmitRejected:
        return Icons.cancel_rounded;
    }
  }
}
