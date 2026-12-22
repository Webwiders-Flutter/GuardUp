import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/repositories/base.repository.dart';
import '../models/withdrawal_filters.model.dart';
import '../models/withdrawal_request.model.dart';

/// Withdrawal requests, read and settled through database functions: they check
/// the WITHDRAWALS permission and join the user's details.
class WithdrawalRepository extends BaseSupabaseRepository<WithdrawalRequest> {
  WithdrawalRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.withdrawalRequests,
        fromJson: WithdrawalRequest.fromJson,
        entityName: 'withdrawal request',
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  /// One page, newest first, and the total number of requests matching
  /// [filters].
  @override
  Future<({List<WithdrawalRequest> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    bool? isActive,
    String? search,
    WithdrawalFilters filters = const WithdrawalFilters(),
    CustomQueryBuilder? customQuery,
  }) async {
    final response = await client.rpc(
      DatabaseFunctions.listWithdrawalRequests,
      params: {
        JsonKeys.pSearch: filters.search ?? search,
        JsonKeys.pStatus: filters.status?.apiValue,
        JsonKeys.pLimit: pageSize,
        JsonKeys.pOffset: (page - 1) * pageSize,
      },
    );
    final body = response as Map<String, dynamic>;
    final items = (body['items'] as List<dynamic>? ?? const [])
        .map((row) => WithdrawalRequest.fromJson(row as Map<String, dynamic>))
        .toList();
    return (data: items, total: (body['total'] as num?)?.toInt() ?? 0);
  }

  /// Accepts a pending request: it becomes completed and the amount is
  /// deducted from the user's wallet.
  Future<void> accept(String id) => _process(id, approve: true);

  /// Rejects a pending request. [reason] is required; the wallet stays as it
  /// was and the reason shows on the user's card.
  Future<void> reject(String id, String reason) =>
      _process(id, approve: false, reason: reason);

  Future<void> _process(
    String id, {
    required bool approve,
    String? reason,
  }) async {
    await client.rpc(
      DatabaseFunctions.processWithdrawal,
      params: {
        JsonKeys.pRequestId: id,
        JsonKeys.pApprove: approve,
        JsonKeys.pReason: reason,
      },
    );
  }
}
