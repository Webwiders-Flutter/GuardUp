import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/repositories/base.repository.dart';
import '../models/withdrawal_request.model.dart';

/// `public.withdrawal_requests`. Requests are created by the
/// `request_withdrawal` function, never by a direct insert.
class WithdrawalRepository
    extends BaseSupabaseRepository<WithdrawalRequestModel> {
  WithdrawalRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.withdrawalRequests,
        fromJson: WithdrawalRequestModel.fromJson,
        entityName: 'withdrawal request',
        searchFields: const [JsonKeys.requestNumber],
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  /// Asks to withdraw the whole wallet balance to [bankAccountId]. Returns the
  /// id of the new request. Fails with the server's message when a request is
  /// already pending or the balance is below the minimum.
  Future<String> request(String bankAccountId) async {
    final id = await client.rpc(
      DatabaseFunctions.requestWithdrawal,
      params: {JsonKeys.pBankAccountId: bankAccountId},
    );
    return id as String;
  }

  /// The signed-in user's requests, newest first. Row level security limits
  /// the table to their own rows.
  Future<({List<WithdrawalRequestModel> data, int total})> getMine({
    required int page,
    required int pageSize,
    String? search,
  }) => getPaginated(page: page, pageSize: pageSize, search: search);

  /// Whether the signed-in user has a request waiting for the admin.
  Future<bool> hasPending() async {
    final rows = await client
        .from(tableName)
        .select(JsonKeys.id)
        .eq(JsonKeys.status, 'pending')
        .limit(1);
    return rows.isNotEmpty;
  }
}
