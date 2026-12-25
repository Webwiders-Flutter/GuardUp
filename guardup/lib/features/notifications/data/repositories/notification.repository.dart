import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/repositories/base.repository.dart';
import '/features/payments/data/enums/transaction_reference_type.enum.dart';
import '../enums/notification_type.enum.dart';
import '../models/notification.model.dart';
import '../models/notification_filters.model.dart';

/// Repository for managing user notifications in Supabase `public.notifications`.
/// Extends [BaseSupabaseRepository] to provide standardized CRUD and pagination.
class NotificationRepository extends BaseSupabaseRepository<NotificationModel> {
  NotificationRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.notifications,
        fromJson: NotificationModel.fromJson,
        entityName: 'notification',
        searchFields: const [
          JsonKeys.title,
          JsonKeys.titleHi,
          JsonKeys.body,
          JsonKeys.bodyHi,
        ],
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  @override
  Future<({List<NotificationModel> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    NotificationFilters? filters,
    String? search,
    String? selectColumnsOverride,
    bool? isActive,
    CustomQueryBuilder? customQuery,
  }) {
    return super.getPaginated(
      page: page,
      pageSize: pageSize,
      search: search,
      isActive: isActive,
      customQuery: (query) {
        if (filters?.type != null) {
          query = query.eq(JsonKeys.type, filters!.type!.apiValue);
        } else if (filters?.category != null &&
            filters!.category != NotificationCategory.all) {
          final matchingTypes = NotificationType.values
              .where((t) => t.category == filters.category)
              .map((t) => t.apiValue)
              .toList();

          if (matchingTypes.isNotEmpty) {
            query = query.inFilter(JsonKeys.type, matchingTypes);
          } else {
            // Category has no database enum types (e.g. Booking, Payment)
            query = query.eq(
              JsonKeys.id,
              '00000000-0000-0000-0000-000000000000',
            );
          }
        }

        if (filters?.isRead != null) {
          query = query.eq(JsonKeys.isRead, filters!.isRead!);
        }

        if (filters?.userId != null && filters!.userId!.isNotEmpty) {
          query = query.eq(JsonKeys.userId, filters.userId!);
        }

        if (filters?.includeAds == false) {
          query = _withoutAds(query);
        }

        if (customQuery != null) {
          query = customQuery(query);
        }
        return query;
      },
    );
  }

  /// Leaves out notifications about ads and about payments for them.
  PostgrestFilterBuilder<List<Map<String, dynamic>>> _withoutAds(
    PostgrestFilterBuilder<List<Map<String, dynamic>>> query,
  ) {
    final adTypes = NotificationType.values
        .where((t) => t.isPromotion)
        .map((t) => t.apiValue)
        .join(',');
    const reference = '${JsonKeys.data}->>${JsonKeys.referenceType}';
    final promotion = TransactionReferenceType.promotion.apiValue;
    return query
        .not(JsonKeys.type, 'in', '($adTypes)')
        // `neq` alone would also leave out rows without a reference type.
        .or('$reference.is.null,$reference.neq.$promotion');
  }

  /// Returns total count of unread notifications for [userId]. Without
  /// [includeAds] the ones about ads are not counted.
  Future<int> getUnreadCount(String userId, {bool includeAds = true}) async {
    final unread = client
        .from(tableName)
        .select(JsonKeys.id)
        .eq(JsonKeys.userId, userId)
        .eq(JsonKeys.isRead, false);
    final response = await (includeAds ? unread : _withoutAds(unread)).count(
      CountOption.exact,
    );

    return response.count;
  }

  /// Marks a specific notification as read.
  Future<void> markAsRead({required String notificationId}) async {
    await client
        .from(tableName)
        .update({
          JsonKeys.isRead: true,
          JsonKeys.readAt: DateTime.now().toIso8601String(),
        })
        .eq(JsonKeys.id, notificationId);
  }

  /// Marks all unread notifications for [userId] as read.
  Future<void> markAllAsRead(String userId) async {
    await client
        .from(tableName)
        .update({
          JsonKeys.isRead: true,
          JsonKeys.readAt: DateTime.now().toIso8601String(),
        })
        .eq(JsonKeys.userId, userId)
        .eq(JsonKeys.isRead, false);
  }

  /// Real-time stream of notifications for [userId].
  Stream<List<NotificationModel>> watchUserNotifications(String userId) {
    return client
        .from(tableName)
        .stream(primaryKey: [JsonKeys.id])
        .eq(JsonKeys.userId, userId)
        .order(JsonKeys.createdAt, ascending: false)
        .map((rows) => rows.map((json) => fromJson(json)).toList());
  }
}
