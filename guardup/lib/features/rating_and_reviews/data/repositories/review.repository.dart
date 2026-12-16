import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/repositories/base.repository.dart';
import '../models/review.model.dart';
import '../models/review_filters.model.dart';
import '../models/review_request.model.dart';

/// Repository for `public.reviews`.
///
/// A guard's and a company's `rating` and `review_count` are kept up to date by
/// the database when a review is created; nothing here writes them.
class ReviewRepository extends BaseSupabaseRepository<ReviewModel> {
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
    String? selectColumnsOverride,
    ReviewFilters filters = const ReviewFilters(),
    CustomQueryBuilder? customQuery,
  }) {
    // `reviews` has no is_active column, so it is never applied.
    var query = buildListQuery(
      select: selectColumnsOverride ?? selectColumns,
      search: search,
    );

    final bodyguardId = filters.bodyguardId;
    if (bodyguardId != null) {
      query = query.contains(JsonKeys.bodyguardIds, [bodyguardId]);
    }
    final companyId = filters.companyId;
    if (companyId != null) {
      query = query.eq(JsonKeys.companyId, companyId);
    }
    final bookingId = filters.bookingId;
    if (bookingId != null) {
      query = query.eq(JsonKeys.bookingId, bookingId);
    }
    final customerId = filters.customerId;
    if (customerId != null) {
      query = query.eq(JsonKeys.customerId, customerId);
    }
    if (customQuery != null) {
      query = customQuery(query);
    }

    return fetchPage(applyDefaultOrder(query), page: page, pageSize: pageSize);
  }

  /// Reviews a completed booking. Fails if it is not the customer's, not
  /// completed, or already reviewed.
  Future<ReviewModel> create(ReviewRequest request) =>
      addOrUpdate(request.toJson());
}
