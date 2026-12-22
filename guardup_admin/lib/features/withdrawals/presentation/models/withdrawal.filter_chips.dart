import '/shared/widgets/table/table_models.dart';
import '../../data/enums/withdrawal_status.enum.dart';

/// Filter chips of the withdrawals table: a chip's value is a
/// [WithdrawalStatus] or null (all).
abstract final class WithdrawalFilterChips {
  static List<TableFilterChip> list() => [
    (label: 'All', value: null),
    for (final status in WithdrawalStatus.values)
      (label: status.label, value: status),
  ];
}
