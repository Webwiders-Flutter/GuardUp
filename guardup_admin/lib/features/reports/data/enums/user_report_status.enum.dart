import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/extensions/context.extension.dart';

/// `public.user_report_status`.
enum UserReportStatus {
  @JsonValue('PENDING')
  pending('PENDING'),

  @JsonValue('IN_REVIEW')
  inReview('IN_REVIEW'),

  @JsonValue('ACTION_TAKEN')
  actionTaken('ACTION_TAKEN'),

  @JsonValue('DISMISSED')
  dismissed('DISMISSED');

  final String apiValue;

  const UserReportStatus(this.apiValue);

  /// Parses a `user_report_status` value; null for an unknown or missing one.
  static UserReportStatus? fromApi(String? value) {
    final normalized = value?.trim().toUpperCase();
    for (final status in UserReportStatus.values) {
      if (status.apiValue == normalized) return status;
    }
    return null;
  }

  bool get isPending => this == UserReportStatus.pending;
  bool get isClosed =>
      this == UserReportStatus.actionTaken ||
      this == UserReportStatus.dismissed;

  String label() => switch (this) {
    UserReportStatus.pending => 'Pending',
    UserReportStatus.inReview => 'In Review',
    UserReportStatus.actionTaken => 'Action Taken',
    UserReportStatus.dismissed => 'Dismissed',
  };

  IconData get icon => switch (this) {
    UserReportStatus.pending => Icons.hourglass_top_rounded,
    UserReportStatus.inReview => Icons.manage_search_rounded,
    UserReportStatus.actionTaken => Icons.gavel_rounded,
    UserReportStatus.dismissed => Icons.do_not_disturb_on_outlined,
  };

  Color color(BuildContext context) {
    final colors = context.colors;
    return switch (this) {
      UserReportStatus.pending => colors.warning,
      UserReportStatus.inReview => colors.info,
      UserReportStatus.actionTaken => colors.success,
      UserReportStatus.dismissed => colors.onSurfaceSecondary,
    };
  }
}
