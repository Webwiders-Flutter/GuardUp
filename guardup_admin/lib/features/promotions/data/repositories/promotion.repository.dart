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
import '../models/ad_run.model.dart';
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
        entityName: 'advertisement',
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
    company:companies!promotions_company_id_fkey(id, user_id, company_name, business_email, company_phone_code, company_phone_number, timezone)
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
      throw ApiException('Advertisement not found. It may have been removed.');
    }
    return fromJson(row);
  }

  /// Publishes an ad. The database refuses dates another ad of the company has.
  Future<void> create(PromotionRequest request, {String? bannerUrl}) async {
    await addOrUpdate(request.toJson(bannerUrl: bannerUrl));
  }

  /// The run dates of the company's ads that have not passed, whatever their
  /// status.
  Future<List<AdRun>> getUnexpiredRuns(String companyId) async {
    final rows = await client
        .from(tableName)
        .select('${JsonKeys.startDate}, ${JsonKeys.endDate}')
        .eq(JsonKeys.companyId, companyId)
        // Two days back covers every time zone's "today"; days before the
        // company's today are never offered anyway.
        .gte(
          JsonKeys.endDate,
          DateTime.now().subtract(const Duration(days: 2)).yyyyMMdd,
        );
    return [
      for (final row in rows)
        (
          start: DateTime.parse(row[JsonKeys.startDate] as String),
          end: DateTime.parse(row[JsonKeys.endDate] as String),
        ),
    ];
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
