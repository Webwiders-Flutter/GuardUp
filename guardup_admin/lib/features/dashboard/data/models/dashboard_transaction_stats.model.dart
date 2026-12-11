import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '/features/transactions/data/enums/transaction_reason.enum.dart';
import '/features/transactions/data/enums/transaction_status.enum.dart';
import '/features/transactions/presentation/screens/transactions_management.screen.dart';
import '/shared/widgets/dashboard/models/dashboard_stats_models.dart';

/// Transaction totals grouped by [TransactionReason] for the admin dashboard.
class DashboardTransactionStats {
  const DashboardTransactionStats({
    this.amountByReason = const {},
    this.countByReason = const {},
  });

  const DashboardTransactionStats.zero()
    : amountByReason = const {},
      countByReason = const {};

  final Map<TransactionReason, double> amountByReason;
  final Map<TransactionReason, int> countByReason;

  double amountForReason(TransactionReason reason) =>
      amountByReason[reason] ?? 0.0;

  int countForReason(TransactionReason reason) => countByReason[reason] ?? 0;

  double get totalAmount =>
      amountByReason.values.fold(0.0, (sum, value) => sum + value);

  DashboardChartData toReasonChartData(
    BuildContext context, {
    TransactionStatus? statusFilter,
  }) {
    return DashboardChartData(
      title: 'Transactions by Reason',
      subtitle: statusFilter == null
          ? 'Total transaction volume grouped by reason (USD)'
          : 'Status: ${statusFilter.label}',
      unitSuffix: ' USD',
      items: [
        for (final reason in TransactionReason.values)
          StatMetricItem(
            id: reason.apiValue,
            title: reason.label,
            value: double.parse(amountForReason(reason).toStringAsFixed(2)),
            color: reason.color(context),
            icon: reason.icon,
            onTap: () => context.push(TransactionsManagementScreen.route),
          ),
      ],
    );
  }
}
