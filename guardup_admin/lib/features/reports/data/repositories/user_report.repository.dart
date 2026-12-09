import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/constants/api/storage_buckets.dart';
import '/core/error/api_exception.dart';
import '/core/repositories/base.repository.dart';
import '/core/services/file_storage/file_storage.dart';
import '../enums/user_report_status.enum.dart';
import '../models/report_message.model.dart';
import '../models/user_report.model.dart';
import '../models/user_report_filters.model.dart';

/// Admin access to `public.user_reports` and the chats they are about (admins
/// pass RLS through `is_admin()`). Users file reports in the app; the admin
/// changes the status and note. See documentation/user_reports.md.
final class UserReportRepository
    extends BaseSupabaseRepository<UserReportModel> {
  UserReportRepository(SupabaseClient client, this._storage)
    : super(
        client: client,
        tableName: DatabaseTables.userReports,
        fromJson: UserReportModel.fromJson,
        entityName: 'report',
        // Computed field `report_search_text(user_reports)`.
        searchFields: const [JsonKeys.reportSearchText],
        selectColumns: _selectColumns,
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  final FileStorageService _storage;

  /// How much of a live chat is loaded.
  static const int liveChatLimit = 200;

  static const String _party =
      'id, name, email, phone_code, phone_number, role, status, profile_image_url, '
      'company:companies!companies_user_id_fkey(id, user_id, company_name)';

  // FK hints: user_reports references users twice.
  static const String _selectColumns =
      '''
    *,
    reporter:users!user_reports_reporter_id_fkey($_party),
    reported:users!user_reports_reported_user_id_fkey($_party),
    booking:bookings!user_reports_booking_id_fkey(
      *,
      ${JsonKeys.isCompleted},
      booking_slots:booking_slots!booking_slots_booking_id_fkey(*)
    )
  ''';

  /// PostgREST error code for a unique constraint violation.
  static const String _uniqueViolation = '23505';

  /// One page of reports, newest first, matching [filters].
  @override
  Future<({List<UserReportModel> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    bool? isActive,
    String? search,
    UserReportFilters filters = const UserReportFilters(),
    CustomQueryBuilder? customQuery,
  }) {
    return super.getPaginated(
      page: page,
      pageSize: pageSize,
      search: filters.search ?? search,
      customQuery: (query) {
        if (filters.status case final status?) {
          query = query.eq(JsonKeys.status, status.apiValue);
        }
        if (filters.bookingId case final bookingId?) {
          query = query.eq(JsonKeys.bookingId, bookingId);
        }
        return customQuery?.call(query) ?? query;
      },
    );
  }

  @override
  Future<UserReportModel> getDetails(String id) async {
    final row = await client
        .from(tableName)
        .select(selectColumns)
        .eq(JsonKeys.id, id)
        .maybeSingle();
    if (row == null) {
      throw ApiException('Report not found. It may have been removed.');
    }
    return fromJson(row);
  }

  /// Moves a report to [status]; [adminNote] replaces the note when given.
  Future<void> updateStatus(
    String id,
    UserReportStatus status, {
    String? adminNote,
  }) async {
    try {
      await addOrUpdate({
        JsonKeys.status: status.apiValue,
        JsonKeys.adminNote: ?adminNote,
      }, id: id);
    } on PostgrestException catch (e) {
      // Only one report per person and booking can be open.
      if (e.code != _uniqueViolation) rethrow;
      throw ApiException(
        'This reporter already has another open report for the booking.',
      );
    }
  }

  /// Other reports against [userId], newest first, and how many there are.
  Future<({List<UserReportModel> data, int total})> getAgainst(
    String userId, {
    required String excludeId,
  }) {
    return super.getPaginated(
      page: 1,
      pageSize: 5,
      customQuery: (query) =>
          query.eq(JsonKeys.reportedUserId, userId).neq(JsonKeys.id, excludeId),
    );
  }

  Future<int> countForBooking(String bookingId) async {
    final response = await client
        .from(tableName)
        .select(JsonKeys.id)
        .eq(JsonKeys.bookingId, bookingId)
        .count(CountOption.exact);
    return response.count;
  }

  /// The chat as it was when the report was made, oldest first.
  Future<List<ReportMessageModel>> getReportedMessages(String reportId) async {
    final rows = await client
        .from(DatabaseTables.userReportMessages)
        .select()
        .eq(JsonKeys.reportId, reportId)
        .order(JsonKeys.sentAt, ascending: true);
    return rows.map(ReportMessageModel.fromJson).toList();
  }

  /// The booking's chat as it is now: its newest [liveChatLimit] messages,
  /// oldest first. Readable only once the booking has a report.
  Future<List<ReportMessageModel>> getLiveMessages(String bookingId) async {
    final conversation = await client
        .from(DatabaseTables.conversations)
        .select(JsonKeys.id)
        .eq(JsonKeys.referenceType, 'BOOKING')
        .eq(JsonKeys.referenceId, bookingId)
        .maybeSingle();
    if (conversation == null) return [];

    final rows = await client
        .from(DatabaseTables.messages)
        .select(
          'message_id:${JsonKeys.id}, sender_id, ${JsonKeys.message}, '
          'attachment_url, attachment_name, latitude, longitude, '
          '${JsonKeys.sentAt}:${JsonKeys.createdAt}',
        )
        .eq(JsonKeys.conversationId, conversation[JsonKeys.id] as String)
        .order(JsonKeys.createdAt, ascending: false)
        .limit(liveChatLimit);
    return rows.reversed.map(ReportMessageModel.fromJson).toList();
  }

  /// A temporary link to a private chat image or file.
  Future<String> getImageUrl(String path) =>
      _storage.createSignedUrl(bucket: StorageBuckets.chat, path: path);

  /// Reports are filed in the app and kept as a record.
  @override
  Future<void> delete(String id) =>
      throw UnsupportedError('Reports are kept as a record.');

  @override
  Future<void> deleteMany(List<String> ids) =>
      throw UnsupportedError('Reports are kept as a record.');
}
