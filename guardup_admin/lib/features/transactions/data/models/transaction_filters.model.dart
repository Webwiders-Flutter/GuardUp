import 'package:flutter/foundation.dart';

import '../enums/transaction_reason.enum.dart';
import '../enums/transaction_reference_type.enum.dart';
import '../enums/transaction_status.enum.dart';

/// Optional scope passed as the route `extra` of [TransactionsManagementScreen]
/// from a User's, Booking's, or Ad's details ("See Transactions").
@immutable
class TransactionScopeFilter {
  const TransactionScopeFilter({
    this.userId,
    this.referenceType,
    this.referenceId,
    required this.label,
  });

  final String? userId;
  final TransactionReferenceType? referenceType;
  final String? referenceId;
  final String label;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransactionScopeFilter &&
          other.userId == userId &&
          other.referenceType == referenceType &&
          other.referenceId == referenceId;

  @override
  int get hashCode => Object.hash(userId, referenceType, referenceId);
}

/// Family argument for [transactionControllerProvider].
typedef TransactionListKey = ({
  TransactionStatus? status,
  TransactionReason? reason,
  TransactionScopeFilter? scope,
});

/// Parameters passed to [TransactionRepository.getPaginated].
@immutable
class TransactionFilters {
  const TransactionFilters({this.status, this.reason, this.scope, this.search});

  final TransactionStatus? status;
  final TransactionReason? reason;
  final TransactionScopeFilter? scope;
  final String? search;
}
