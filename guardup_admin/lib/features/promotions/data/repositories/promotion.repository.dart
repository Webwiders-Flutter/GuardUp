import '/features/users/data/models/company.model.dart';
import '/features/users/data/enums/user_status.enum.dart';
import '../models/promotion_request.model.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/repositories/base.repository.dart';
import '../enums/promotion_status.enum.dart';
import '../models/promotion.model.dart';
import '../models/promotion_filters.model.dart';

/// Admin access to `public.promotions` (admins pass RLS through `is_admin()`).
/// Companies create and edit ads in the app; the admin views, publishes,
/// suspends and restores them. See documentation/promotions.md.
class PromotionRepository extends BaseSupabaseRepository<PromotionModel> {
  PromotionRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.promotions,
        fromJson: PromotionModel.fromJson,
        entityName: 'ad',
        searchFields: const [
          JsonKeys.title,
          JsonKeys.description,
          // Computed field `company_name(promotions)`.
          JsonKeys.companyName,
        ],
        selectColumns: _selectColumns,
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  static const String _selectColumns = '''
    *,
    company:companies!promotions_company_id_fkey(id, user_id, company_name, business_email, company_phone_code, company_phone_number)
  ''';

  /// One page of ads, newest first, matching [filters].
  @override
  Future<({List<PromotionModel> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    bool? isActive,
    String? search,
    PromotionFilters filters = const PromotionFilters(),
    CustomQueryBuilder? customQuery,
  }) {
    return super.getPaginated(
      page: page,
      pageSize: pageSize,
      search: filters.search ?? search,
      customQuery: (query) {
        final company = filters.company;
        if (company != null) {
          query = query.eq(JsonKeys.companyId, company.id);
        }
        final today = DateTime.now().yyyyMMdd;
        final status = filters.status;
        if (status != null) {
          query = query.eq(JsonKeys.status, status.apiValue);
          // A suspended ad stays suspended whatever its dates.
          if (!status.isBlocked) query = query.gte(JsonKeys.endDate, today);
        }
        if (filters.expired) {
          query = query
              .neq(JsonKeys.status, PromotionStatus.blocked.apiValue)
              .lt(JsonKeys.endDate, today);
        }
        return customQuery?.call(query) ?? query;
      },
    );
  }

  @override
  Future<PromotionModel> getDetails(String id) async {
    final row = await client
        .from(tableName)
        .select(selectColumns)
        .eq(JsonKeys.id, id)
        .maybeSingle();
    if (row == null) {
      throw ApiException('Ad not found. It may have been removed.');
    }
    return fromJson(row);
  }

  /// Publishes an ad. The database refuses a second unexpired ad for a company.
  Future<void> create(
    PromotionRequest request, {
    required String bannerUrl,
  }) async {
    await addOrUpdate(request.toJson(bannerUrl: bannerUrl));
  }

  /// Whether the company has an ad that has not passed its end date, whatever
  /// its status.
  Future<bool> hasUnexpired(String companyId) async {
    final rows = await client
        .from(tableName)
        .select(JsonKeys.id)
        .eq(JsonKeys.companyId, companyId)
        .gte(JsonKeys.endDate, DateTime.now().yyyyMMdd)
        .limit(1);
    return rows.isNotEmpty;
  }

  /// One page of companies with an active account, by name. Only their ads are
  /// shown to customers.
  Future<({List<CompanyModel> data, int total})> getActiveCompanies({
    required int page,
    required int pageSize,
    String? search,
  }) async {
    var query = client
        .from(DatabaseTables.companies)
        .select('${JsonKeys.id}, ${JsonKeys.userId}, ${JsonKeys.companyName}')
        .eq(JsonKeys.accountStatus, UserStatus.active.apiValue);

    final text = search?.trim() ?? '';
    if (text.isNotEmpty) {
      query = query.ilike(JsonKeys.companyName, '%$text%');
    }

    final response = await query
        .order(JsonKeys.companyName, ascending: true)
        .range((page - 1) * pageSize, page * pageSize - 1)
        .count(CountOption.exact);

    return (
      data: response.data.map(CompanyModel.fromJson).toList(),
      total: response.count,
    );
  }

  /// Blocks an ad; the database notifies the company with [reason].
  Future<void> suspend(String id, {required String reason}) async {
    await addOrUpdate({
      JsonKeys.status: PromotionStatus.blocked.apiValue,
      JsonKeys.suspensionReason: reason,
    }, id: id);
  }

  /// Switches a suspended ad on again; the database clears the reason and
  /// notifies the company.
  Future<void> restore(String id) async {
    await addOrUpdate({
      JsonKeys.status: PromotionStatus.active.apiValue,
    }, id: id);
  }
}
