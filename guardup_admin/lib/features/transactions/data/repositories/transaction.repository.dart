import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/repositories/base.repository.dart';
import '/features/users/data/models/user_model.dart';
import '../models/transaction.model.dart';
import '../models/transaction_filters.model.dart';

/// Admin read-only access to `public.transactions` (admins pass RLS via
/// `is_admin()`).
final class TransactionRepository
    extends BaseSupabaseRepository<TransactionModel> {
  TransactionRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.transactions,
        fromJson: TransactionModel.fromJson,
        entityName: 'transaction',
        searchFields: const [JsonKeys.title, JsonKeys.gatewayId],
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  /// Search over the booking/transaction columns plus the related user
  /// (name, email, phone), or null when [search] is empty.
  Future<String?> _searchFilter(String? search) async {
    final text = search?.trim() ?? '';
    if (text.isEmpty) return null;
    return buildSearchFilterWithUsers(text, JsonKeys.userId);
  }

  /// One page of transactions, newest first, matching [filters], with [user]
  /// hydrated from `public.users`.
  @override
  Future<({List<TransactionModel> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    bool? isActive,
    String? search,
    TransactionFilters filters = const TransactionFilters(),
    CustomQueryBuilder? customQuery,
  }) async {
    final searchFilter = await _searchFilter(filters.search ?? search);
    final result = await super.getPaginated(
      page: page,
      pageSize: pageSize,
      customQuery: (query) {
        if (searchFilter != null) query = query.or(searchFilter);
        final status = filters.status;
        if (status != null) {
          query = query.eq(JsonKeys.status, status.apiValue);
        }
        final reason = filters.reason;
        if (reason != null) {
          query = query.eq(JsonKeys.reason, reason.apiValue);
        }
        final scope = filters.scope;
        if (scope != null) {
          if (scope.userId != null && scope.userId!.isNotEmpty) {
            query = query.eq(JsonKeys.userId, scope.userId!);
          }
          if (scope.referenceType != null) {
            query = query.eq(
              JsonKeys.referenceType,
              scope.referenceType!.apiValue,
            );
          }
          if (scope.referenceId != null && scope.referenceId!.isNotEmpty) {
            query = query.eq(JsonKeys.referenceId, scope.referenceId!);
          }
        }
        return customQuery?.call(query) ?? query;
      },
    );

    final hydrated = await _hydrateUsers(result.data);
    return (data: hydrated, total: result.total);
  }

  Future<List<TransactionModel>> _hydrateUsers(
    List<TransactionModel> items,
  ) async {
    final userIds = items.map((t) => t.userId).toSet().toList();
    if (userIds.isEmpty) return items;

    final rows = await client
        .from(DatabaseTables.users)
        .select(
          'id, name, email, phone_code, phone_number, role, profile_image_url',
        )
        .inFilter(JsonKeys.id, userIds);

    final usersById = <String, UserModel>{};
    for (final row in rows as List<dynamic>) {
      final user = UserModel.fromJson(row as Map<String, dynamic>);
      usersById[user.id] = user;
    }

    return items.map((t) => t.copyWith(user: usersById[t.userId])).toList();
  }

  /// Total of the completed credits to admin accounts, computed in SQL.
  Future<double> getAdminTotalEarnings() async {
    final result = await client.rpc(DatabaseFunctions.getAdminTotalEarnings);
    return (result as num?)?.toDouble() ?? 0.0;
  }
}
