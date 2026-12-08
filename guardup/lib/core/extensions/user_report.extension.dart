import 'package:flutter/widgets.dart';

import '/core/extensions/localization.extension.dart';
import '/features/reports/data/enums/user_report_reason.enum.dart';

extension UserReportReasonX on UserReportReason {
  String label(BuildContext context) => switch (this) {
    UserReportReason.harassment => context.l10n.reportReasonHarassment,
    UserReportReason.fraud => context.l10n.reportReasonFraud,
    UserReportReason.noShow => context.l10n.reportReasonNoShow,
    UserReportReason.unprofessional => context.l10n.reportReasonUnprofessional,
    UserReportReason.other => context.l10n.reportReasonOther,
  };
}
