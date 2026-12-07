import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';
import '/gen/app_localizations.dart';

enum VerificationStatus {
  @JsonValue('PENDING')
  pending('PENDING'),

  @JsonValue('APPROVED')
  verified('APPROVED'),

  @JsonValue('REJECTED')
  rejected('REJECTED'),

  @JsonValue('RESUBMITTED')
  resubmitted('RESUBMITTED'),

  @JsonValue('RESUBMIT_REJECTED')
  resubmitRejected('RESUBMIT_REJECTED');

  final String apiValue;

  const VerificationStatus(this.apiValue);

  bool get isPending => this == VerificationStatus.pending;
  bool get isVerified => this == VerificationStatus.verified;
  bool get isRejected => this == VerificationStatus.rejected;
  bool get isResubmitted => this == VerificationStatus.resubmitted;
  bool get isResubmitRejected => this == VerificationStatus.resubmitRejected;

  String label([AppLocalizations? l10n]) {
    switch (this) {
      case VerificationStatus.pending:
        return 'Pending';
      case VerificationStatus.verified:
        return 'Verified';
      case VerificationStatus.rejected:
        return 'Rejected';
      case VerificationStatus.resubmitted:
        return 'Resubmitted';
      case VerificationStatus.resubmitRejected:
        return 'Resubmit Rejected';
    }
  }

  Color color(BuildContext context) {
    final colors = context.colors;
    switch (this) {
      case VerificationStatus.pending:
        return colors.warning;
      case VerificationStatus.verified:
        return colors.success;
      case VerificationStatus.rejected:
      case VerificationStatus.resubmitRejected:
        return colors.error;
      case VerificationStatus.resubmitted:
        return colors.info;
    }
  }

  IconData get icon {
    switch (this) {
      case VerificationStatus.pending:
        return Icons.pending_outlined;
      case VerificationStatus.verified:
        return Icons.check_circle_outline_rounded;
      case VerificationStatus.rejected:
      case VerificationStatus.resubmitRejected:
        return Icons.cancel_outlined;
      case VerificationStatus.resubmitted:
        return Icons.upload_file_rounded;
    }
  }

  static VerificationStatus fromString(String? value) {
    switch (value?.toUpperCase()) {
      case 'VERIFIED':
      case 'APPROVED':
        return VerificationStatus.verified;
      case 'REJECTED':
        return VerificationStatus.rejected;
      case 'RESUBMITTED':
        return VerificationStatus.resubmitted;
      case 'RESUBMIT_REJECTED':
        return VerificationStatus.resubmitRejected;
      default:
        return VerificationStatus.pending;
    }
  }
}
