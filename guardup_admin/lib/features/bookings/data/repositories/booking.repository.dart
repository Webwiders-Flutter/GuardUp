import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/error/api_exception.dart';
import '/core/repositories/base.repository.dart';
import '/features/users/data/models/bodyguard.model.dart';
import '../enums/booking_party.enum.dart';
import '../enums/booking_status.enum.dart';
import '../models/booking.model.dart';
import '../models/booking_filters.model.dart';

/// Admin access to `public.bookings` (admins pass RLS through `is_admin()`).
/// Customers, bodyguards and companies create, confirm, reject and cancel
/// bookings in the app; the admin only views them and can delete one
/// ([delete], slots cascade). See documentation/bookings.md.
final class BookingRepository extends BaseSupabaseRepository<BookingModel> {
  BookingRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.bookings,
        fromJson: BookingModel.fromJson,
        entityName: 'booking',
        searchFields: const [JsonKeys.bookingNumber, JsonKeys.address],
        selectColumns: _selectColumns,
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  // FK hints: bookings references users twice (customer_id, cancelled_by).
  static const String _selectColumns =
      '''
    *,
    is_completed,
    customer_info,
    customer:users!bookings_customer_id_fkey(id, name, email, phone_code, phone_number, role, profile_image_url),
    company:companies!bookings_company_id_fkey(id, user_id, company_name, company_phone_code, company_phone_number),
    booking_slots:booking_slots!booking_slots_booking_id_fkey(*, bodyguard:bodyguards(*))
  ''';

  static const String _bodyguardSelect =
      '*, company:companies!bodyguards_company_id_fkey(id, user_id, company_name, company_phone_code, company_phone_number)';

  /// One page of bookings, newest first, matching [filters].
  @override
  Future<({List<BookingModel> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    BookingFilters? filters,
  }) async {
    return asyncHandler(() async {
      var query = _client.from(DatabaseTables.bookings).select(_selectQuery);

      // Status filter
      if (filters?.status != null) {
        query = query.eq(JsonKeys.status, filters!.status!.apiValue);
      }

      // Date range filter
      if (filters?.startDate != null) {
        query = query.gte(
          JsonKeys.createdAt,
          filters!.startDate!.toIso8601String(),
        );
      }
      if (filters?.endDate != null) {
        query = query.lte(
          JsonKeys.createdAt,
          filters!.endDate!.toIso8601String(),
        );
      }

      // Search filter across booking number, address, and customer name/email
      if (filters?.searchQuery != null &&
          filters!.searchQuery!.trim().isNotEmpty) {
        final term = filters.searchQuery!.trim();

        // Search matching customer IDs from public.users by name or email
        final matchingUsers = await _client
            .from(DatabaseTables.users)
            .select(JsonKeys.id)
            .or('name.ilike.%$term%,email.ilike.%$term%')
            .limit(50);

        final matchingCustomerIds = (matchingUsers as List)
            .map((u) => (u as Map<String, dynamic>)[JsonKeys.id] as String)
            .toList();

        if (matchingCustomerIds.isNotEmpty) {
          final customerInList = matchingCustomerIds
              .map((id) => '"$id"')
              .join(',');
          query = query.or(
            'booking_number.ilike.%$term%,address.ilike.%$term%,customer_id.in.($customerInList)',
          );
        } else {
          query = query.or(
            'booking_number.ilike.%$term%,address.ilike.%$term%',
          );
        }
      }

      final from = (page - 1) * pageSize;
      final to = from + pageSize - 1;

      final response = await query
          .order(JsonKeys.createdAt, ascending: false)
          .range(from, to)
          .count(CountOption.exact);

      final records = (response.data as List)
          .map((json) => BookingModel.fromJson(json as Map<String, dynamic>))
          .toList();

      return (data: records, total: response.count);
    });
  }

  /// Retrieves full booking details by ID. Returns null if deleted or not found.
  Future<BookingModel?> getDetails(String id) async {
    return asyncHandler(() async {
      final response = await _client
          .from(DatabaseTables.bookings)
          .select(_selectQuery)
          .eq(JsonKeys.id, id)
          .maybeSingle();

      if (response == null) {
        return null;
      }

    final booking = fromJson(row);
    if (booking.bodyguardIds.isEmpty) return booking;

    final guardRows = await client
        .from(DatabaseTables.bodyguards)
        .select(_bodyguardSelect)
        .inFilter(JsonKeys.id, booking.bodyguardIds);
    final guardsById = {
      for (final guardRow in guardRows)
        guardRow[JsonKeys.id] as String: BodyguardModel.fromJson(guardRow),
    };

    return booking.copyWith(
      bodyguards: [
        for (final guardId in booking.bodyguardIds) ?guardsById[guardId],
      ],
    );
  }

  // TODO(bookings): will remove this. Admin cancel is temporary; bookings are
  // cancelled by their parties in the app.
  /// Cancels the booking with [reason], recording the signed-in admin as
  /// `cancelled_by`.
  Future<void> cancel(String id, {required String reason}) async {
    final rows = await client
        .from(tableName)
        .update({
          JsonKeys.status: BookingStatus.cancelled.apiValue,
          JsonKeys.cancellationReason: reason.trim(),
          JsonKeys.cancelledBy: client.auth.currentUser?.id,
          JsonKeys.cancelledAt: DateTime.now().toUtc().toIso8601String(),
        })
        .eq(JsonKeys.id, id)
        .select(JsonKeys.id);
    if (rows.isEmpty) {
      throw ApiException('Booking not found. It may have been removed.');
    }
  }

  /// Bookings are created and edited in the app, never by an admin.
  @override
  Future<BookingModel> addOrUpdate(Map<String, dynamic> data, {String? id}) =>
      throw UnsupportedError('Bookings are managed in the app.');
}
