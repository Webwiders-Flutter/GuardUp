import 'package:equatable/equatable.dart';

import '../enums/transaction_reference_type.enum.dart';
import '../enums/transaction_status.enum.dart';
import '../enums/transaction_type.enum.dart';

/// Filter criteria for querying paginated user transactions.
class TransactionFilters extends Equatable {
  const TransactionFilters({
    this.type,
    this.status,
    this.referenceType,
    this.fromDate,
    this.toDate,
  });

  final TransactionType? type;
  final TransactionStatus? status;
  final TransactionReferenceType? referenceType;
  final DateTime? fromDate;
  final DateTime? toDate;

  TransactionFilters copyWith({
    TransactionType? type,
    bool clearType = false,
    TransactionStatus? status,
    bool clearStatus = false,
    TransactionReferenceType? referenceType,
    bool clearReferenceType = false,
    DateTime? fromDate,
    bool clearFromDate = false,
    DateTime? toDate,
    bool clearToDate = false,
  }) {
    return TransactionFilters(
      type: clearType ? null : (type ?? this.type),
      status: clearStatus ? null : (status ?? this.status),
      referenceType: clearReferenceType
          ? null
          : (referenceType ?? this.referenceType),
      fromDate: clearFromDate ? null : (fromDate ?? this.fromDate),
      toDate: clearToDate ? null : (toDate ?? this.toDate),
    );
  }

  @override
  List<Object?> get props => [type, status, referenceType, fromDate, toDate];
}
