import 'package:flutter_test/flutter_test.dart';
import 'package:guardup_admin/features/transactions/data/enums/transaction_status.enum.dart';
import 'package:guardup_admin/features/transactions/data/models/transaction.model.dart';
import 'package:guardup_admin/features/transactions/presentation/models/transaction.filter_chips.dart';

Map<String, dynamic> _row({required String status, String? rejectionReason}) =>
    {
      'id': 't1',
      'user_id': 'u1',
      'amount': 120,
      'currency': 'usd',
      'type': 'debit',
      'status': status,
      'reason': 'withdrawal',
      'title': 'Withdrawal request',
      'rejection_reason': rejectionReason,
    };

void main() {
  test('a rejected withdrawal keeps its status and reason', () {
    final item = TransactionModel.fromJson(
      _row(status: 'rejected', rejectionReason: 'Wrong account number'),
    );

    expect(item.status, TransactionStatus.rejected);
    expect(item.rejectionReason, 'Wrong account number');
  });

  test('other transactions have no rejection reason', () {
    final item = TransactionModel.fromJson(_row(status: 'completed'));

    expect(item.status, TransactionStatus.completed);
    expect(item.rejectionReason, isNull);
  });

  test('Rejected is offered as a status filter', () {
    expect(
      TransactionStatusFilterChips.list().map((chip) => chip.value),
      contains(TransactionStatus.rejected),
    );
  });
}
