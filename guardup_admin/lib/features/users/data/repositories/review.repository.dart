import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/repositories/base.repository.dart';
import '../models/review.model.dart';
import '../models/review_filters.model.dart';

/// Admin read-only access to `public.reviews` (admins pass RLS via `is_admin()`).
final class ReviewRepository extends BaseSupabaseRepository<ReviewModel> {
  ReviewRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.reviews,
        fromJson: ReviewModel.fromJson,
        entityName: 'review',
        searchFields: const [JsonKeys.reviewText, JsonKeys.customerName],
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  /// One page of reviews matching [filters], newest first.
  @override
  Future<({List<ReviewModel> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    bool? isActive,
    String? search,
    ReviewFilters filters = const ReviewFilters(),
    CustomQueryBuilder? customQuery,
  }) {
    return super.getPaginated(
      page: page,
      pageSize: pageSize,
      search: filters.search ?? search,
      customQuery: (query) {
        if (filters.bodyguardId != null) {
          query = query.contains(JsonKeys.bodyguardIds, [filters.bodyguardId!]);
        }
        if (filters.companyId != null) {
          query = query.eq(JsonKeys.companyId, filters.companyId!);
        }
        if (filters.customerId != null) {
          query = query.eq(JsonKeys.customerId, filters.customerId!);
        }
        return customQuery?.call(query) ?? query;
      },
    );
  }
}
