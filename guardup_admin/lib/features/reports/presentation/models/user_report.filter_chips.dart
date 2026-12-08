import '/shared/widgets/table/table_models.dart';
import '../../data/enums/user_report_status.enum.dart';

/// Filter chips of the reports table; a chip's value is its [UserReportStatus]
/// (null = all).
abstract final class UserReportFilterChips {
  static List<TableFilterChip> list() => [
    (label: 'All', value: null),
    for (final status in UserReportStatus.values)
      (label: status.label(), value: status),
  ];
}
