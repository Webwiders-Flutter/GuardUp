import '/shared/widgets/table/table_models.dart';
import '../../data/enums/transaction_reason.enum.dart';
import '../../data/enums/transaction_status.enum.dart';

/// Filter chips for [TransactionStatus] (null = all).
abstract final class TransactionStatusFilterChips {
  static List<TableFilterChip> list() => [
    (label: 'All', value: null),
    for (final status in TransactionStatus.values)
      (label: status.label, value: status),
  ];
}

/// Filter chips for [TransactionReason] (null = all).
abstract final class TransactionReasonFilterChips {
  static List<TableFilterChip> list() => [
    (label: 'All Reasons', value: null),
    for (final reason in TransactionReason.values)
      (label: reason.label, value: reason),
  ];
}
