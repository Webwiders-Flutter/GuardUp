import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/repositories/base.repository.dart';
import '../enums/transaction_reference_type.enum.dart';
import '../enums/transaction_status.enum.dart';
import '../enums/transaction_type.enum.dart';
import '../models/transaction.model.dart';

/// `public.transactions`: Wallet and payment ledger entries for users, guards,
/// and companies.
class TransactionRepository extends BaseSupabaseRepository<TransactionModel> {
  TransactionRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.transactions,
        fromJson: TransactionModel.fromJson,
        entityName: 'transaction',
        searchFields: const [
          JsonKeys.title,
          JsonKeys.gateway,
          JsonKeys.gatewayId,
        ],
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  @override
  String? buildSearchFilter(String queryStr) {
    final sanitized = queryStr.replaceAll('"', '').trim();
    if (sanitized.isEmpty) return null;
    final filters = <String>[
      ...searchFields.map((field) => '$field.ilike."%$sanitized%"'),
      if (_uuidRegex.hasMatch(sanitized)) ...[
        '${JsonKeys.id}.eq.$sanitized',
        '${JsonKeys.referenceId}.eq.$sanitized',
      ],
      if (double.tryParse(sanitized) case final amount?)
        '${JsonKeys.amount}.eq.$amount',
    ];
    return filters.join(',');
  }

  /// Fetches paginated transactions for [userId], newest first. Without
  /// [includeAds] the ones for advertisements are left out, also of the total.
  Future<({List<TransactionModel> data, int total})> getForUser({
    required String userId,
    int page = 1,
    int pageSize = 20,
    TransactionType? type,
    TransactionStatus? status,
    TransactionReferenceType? referenceType,
    DateTime? fromDate,
    DateTime? toDate,
    String? search,
    bool includeAds = true,
  }) {
    return getPaginated(
      page: page,
      pageSize: pageSize,
      search: search,
      customQuery: (query) {
        var filtered = query.eq(JsonKeys.userId, userId);
        if (type != null) {
          filtered = filtered.eq(JsonKeys.type, type.name);
        }
        if (status != null) {
          filtered = filtered.eq(JsonKeys.status, status.name);
        }
        if (referenceType != null) {
          filtered = filtered.eq('reference_type', referenceType.name);
        }
        if (!includeAds) {
          // `neq` alone would also leave out rows without a reference type.
          filtered = filtered.or(
            '${JsonKeys.referenceType}.is.null,'
            '${JsonKeys.referenceType}.neq.'
            '${TransactionReferenceType.promotion.apiValue}',
          );
        }
        if (fromDate != null) {
          filtered = filtered.gte(
            JsonKeys.createdAt,
            fromDate.toUtc().toIso8601String(),
          );
        }
        if (toDate != null) {
          filtered = filtered.lte(
            JsonKeys.createdAt,
            toDate.toUtc().toIso8601String(),
          );
        }
        return filtered;
      },
    );
  }

  /// Fetches all transactions linked to a specific [referenceId] and
  /// [referenceType] (e.g. a booking or promotion).
  Future<List<TransactionModel>> getByReference({
    required String referenceId,
    required TransactionReferenceType referenceType,
  }) async {
    final rows = await client
        .from(tableName)
        .select()
        .eq('reference_id', referenceId)
        .eq('reference_type', referenceType.name)
        .order(JsonKeys.createdAt, ascending: false);

    return (rows as List<dynamic>)
        .map((r) => TransactionModel.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  /// The wallet balance, computed by the database: completed booking credits
  /// minus debits, minus withdrawals that are pending or paid.
  Future<double> getBalance() async {
    final balance = await client.rpc(DatabaseFunctions.getMyWalletBalance);
    return (balance as num?)?.toDouble() ?? 0.0;
  }
}
