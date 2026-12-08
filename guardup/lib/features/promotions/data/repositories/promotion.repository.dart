import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/repositories/base.repository.dart';
import '/features/company/company.dart';
import '../enums/promotion_status.enum.dart';
import '../enums/promotion_tab.enum.dart';
import '../models/promotion.model.dart';
import '../models/promotion_filters.model.dart';
import '../models/promotion_request.model.dart';

/// Repository for company ads (`public.promotions`).
class PromotionRepository extends BaseSupabaseRepository<PromotionModel> {
  PromotionRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.promotions,
        fromJson: PromotionModel.fromJson,
        entityName: 'promotion',
        searchFields: const [JsonKeys.title, JsonKeys.description],
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  /// The ad with the company it advertises, in the same shape as the company
  /// list so it can open the company details screen.
  static const String _selectWithCompany =
      '*, company:${DatabaseTables.companies}'
      '(${CompanyRepository.listingSelectColumns})';

  /// One page of ads matching [filters], newest first.
  @override
  Future<({List<PromotionModel> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    bool? isActive,
    String? search,
    String? selectColumnsOverride,
    PromotionFilters filters = const PromotionFilters(),
    CustomQueryBuilder? customQuery,
  }) {
    var query = buildListQuery(
      select: selectColumnsOverride ?? selectColumns,
      isActive: isActive,
      search: search,
    );

    final companyId = filters.companyId;
    if (companyId != null) {
      query = query.eq(JsonKeys.companyId, companyId);
    }
    final tab = filters.tab;
    if (tab != null) {
      query = _inTab(query, tab);
    }
    if (customQuery != null) {
      query = customQuery(query);
    }

    return fetchPage(applyDefaultOrder(query), page: page, pageSize: pageSize);
  }

  /// Mirrors `PromotionModelX.phaseOn`: a blocked ad is listed under "off"
  /// whatever its dates.
  PostgrestFilterBuilder<List<Map<String, dynamic>>> _inTab(
    PostgrestFilterBuilder<List<Map<String, dynamic>>> query,
    PromotionTab tab,
  ) {
    final today = DateTime.now().yyyyMMdd;
    final active = PromotionStatus.active.apiValue;
    final deactive = PromotionStatus.deactive.apiValue;
    final blocked = PromotionStatus.blocked.apiValue;

    return switch (tab) {
      PromotionTab.active =>
        query.eq(JsonKeys.status, active).gte(JsonKeys.endDate, today),
      PromotionTab.off => query.or(
        '${JsonKeys.status}.eq.$blocked,'
        'and(${JsonKeys.status}.eq.$deactive,${JsonKeys.endDate}.gte.$today)',
      ),
      PromotionTab.expired =>
        query.neq(JsonKeys.status, blocked).lt(JsonKeys.endDate, today),
    };
  }

  /// Up to [limit] running ads in random order, picked by the database.
  Future<List<PromotionModel>> getRandomLive({required int limit}) async {
    final rows = await client
        .rpc(
          DatabaseFunctions.getRandomLivePromotions,
          params: {JsonKeys.pLimit: limit},
        )
        .select(_selectWithCompany);

    return (rows as List)
        .map((row) => fromJson(row as Map<String, dynamic>))
        .toList();
  }

  /// Creates an ad, or updates the one with [id].
  Future<PromotionModel> createOrUpdate(
    PromotionRequest request, {
    String? id,
  }) => addOrUpdate(request.toJson(), id: id);

  /// Whether the company has an ad that has not passed its end date, whatever
  /// its status. A company may have only one such ad.
  Future<bool> hasUnexpired(String companyId) async {
    final rows = await client
        .from(tableName)
        .select(JsonKeys.id)
        .eq(JsonKeys.companyId, companyId)
        .gte(JsonKeys.endDate, DateTime.now().yyyyMMdd)
        .limit(1);
    return rows.isNotEmpty;
  }

  /// Whether any ad still shows the banner at [url] (a repost shares it).
  Future<bool> isBannerInUse(String url) async {
    final rows = await client
        .from(tableName)
        .select(JsonKeys.id)
        .eq(JsonKeys.bannerUrl, url)
        .limit(1);
    return rows.isNotEmpty;
  }

  /// Switches an ad on or off. Only admins can set or lift
  /// [PromotionStatus.blocked].
  Future<PromotionModel> setStatus(String id, PromotionStatus status) =>
      addOrUpdate({JsonKeys.status: status.apiValue}, id: id);
}
