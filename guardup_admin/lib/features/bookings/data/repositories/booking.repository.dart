import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/error/api_exception.dart';
import '/core/repositories/base.repository.dart';
import '/features/users/data/models/bodyguard.model.dart';
import '../enums/booking_party.enum.dart';
import '../models/booking.model.dart';
import '../models/booking_filters.model.dart';

/// Admin access to `public.bookings` (admins pass RLS through `is_admin()`).
/// Customers, bodyguards and companies create, confirm, reject and cancel
/// bookings in the app; the admin only views them. See
/// documentation/bookings.md.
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
    ${JsonKeys.isCompleted},
    customer:users!bookings_customer_id_fkey(id, name, email, phone_code, phone_number, role, profile_image_url),
    company:companies!bookings_company_id_fkey(id, user_id, company_name, company_phone_code, company_phone_number),
    review:${DatabaseTables.reviews}(*),
    location_shares:${DatabaseTables.bookingLocationShares}(*),
    booking_slots:booking_slots!booking_slots_booking_id_fkey(*, bodyguard:bodyguards(*))
  ''';

  static const String _bodyguardSelect =
      '*, company:companies!bodyguards_company_id_fkey(id, user_id, company_name, company_phone_code, company_phone_number)';

  /// Search over booking number and address plus the customer (name, email,
  /// phone), the assigned guards (name) and the company (name), or null when
  /// [search] is empty. Related rows are looked up first because PostgREST
  /// cannot OR a parent column with an embedded one.
  Future<String?> _searchFilter(String? search) async {
    final text = search?.trim().replaceAll(RegExp(r'[",()]'), '') ?? '';
    if (text.isEmpty) return null;
    final base = await buildSearchFilterWithUsers(text, JsonKeys.customerId);

    final guardRows = await client
        .from(DatabaseTables.bodyguards)
        .select(JsonKeys.id)
        .ilike(JsonKeys.name, '%$text%')
        .limit(200);
    final companyRows = await client
        .from(DatabaseTables.companies)
        .select(JsonKeys.id)
        .ilike(JsonKeys.companyName, '%$text%')
        .limit(200);
    final guardIds = [for (final r in guardRows) r[JsonKeys.id] as String];
    final companyIds = [for (final r in companyRows) r[JsonKeys.id] as String];

    return [
      ?base,
      if (guardIds.isNotEmpty)
        '${JsonKeys.bodyguardIds}.ov.{${guardIds.join(',')}}',
      if (companyIds.isNotEmpty)
        '${JsonKeys.companyId}.in.(${companyIds.join(',')})',
    ].join(',');
  }

  /// One page of bookings, newest first, matching [filters].
  @override
  Future<({List<BookingModel> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    bool? isActive,
    String? search,
    BookingFilters filters = const BookingFilters(),
    CustomQueryBuilder? customQuery,
  }) async {
    final searchFilter = await _searchFilter(filters.search ?? search);
    return super.getPaginated(
      page: page,
      pageSize: pageSize,
      customQuery: (query) {
        if (searchFilter != null) query = query.or(searchFilter);
        final status = filters.status;
        if (status != null) {
          query = query.eq(JsonKeys.status, status.apiValue);
        }
        final party = filters.party;
        if (party != null) {
          query = switch (party.party) {
            BookingParty.customer => query.eq(JsonKeys.customerId, party.id),
            BookingParty.company => query.eq(JsonKeys.companyId, party.id),
            BookingParty.bodyguard => query.contains(JsonKeys.bodyguardIds, [
              party.id,
            ]),
          };
        }
        return customQuery?.call(query) ?? query;
      },
    );
  }

  /// One booking with its customer, company, slots (in date order) and the
  /// assigned bodyguards (in [BookingModel.bodyguardIds] order).
  @override
  Future<BookingModel> getDetails(String id) async {
    final row = await client
        .from(tableName)
        .select(selectColumns)
        .eq(JsonKeys.id, id)
        .order(JsonKeys.startDate, referencedTable: JsonKeys.bookingSlots)
        .order(JsonKeys.startTime, referencedTable: JsonKeys.bookingSlots)
        .maybeSingle();
    if (row == null) {
      throw ApiException('Booking not found. It may have been removed.');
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

  /// Bookings are created and changed only in the app, never by an admin.
  @override
  Future<BookingModel> addOrUpdate(Map<String, dynamic> data, {String? id}) =>
      throw UnsupportedError('Bookings are managed in the app.');

  /// Admins cannot delete bookings.
  @override
  Future<void> delete(String id) =>
      throw UnsupportedError('Bookings are managed in the app.');

  /// Admins cannot delete bookings.
  @override
  Future<void> deleteMany(List<String> ids) =>
      throw UnsupportedError('Bookings are managed in the app.');

  /// Admins cannot change bookings.
  @override
  Future<List<BookingModel>> updateMany(
    Map<String, dynamic> data,
    List<String> ids,
  ) => throw UnsupportedError('Bookings are managed in the app.');
}
