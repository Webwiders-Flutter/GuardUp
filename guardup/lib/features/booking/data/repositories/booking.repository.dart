import '/features/body_guard/data/models/user_availability.model.dart';
import '../models/booking_period.model.dart';

import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/error/api_exception.dart';
import '/core/repositories/base.repository.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '../enums/booking_status.enum.dart';
import '../enums/shared_location_status.enum.dart';
import '../models/booking.model.dart';
import '../models/booking_filters.model.dart';
import '../models/booking_location_share.model.dart';
import '../models/booking_slot.model.dart';
import '../models/create_booking_request.model.dart';

/// Repository for `public.bookings` and `public.booking_slots`.
class BookingRepository extends BaseSupabaseRepository<BookingModel> {
  BookingRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.bookings,
        fromJson: BookingModel.fromJson,
        entityName: 'booking',
        searchFields: const [JsonKeys.bookingNumber, JsonKeys.address],
        selectColumns: _selectColumns,
        // Latest booking start first (`starts_at` computed field).
        primarySortColumn: JsonKeys.startsAt,
        primarySortAscending: false,
        secondarySortColumn: JsonKeys.createdAt,
        secondarySortAscending: false,
      );

  static const String _selectColumns =
      '''
    *,
    ${JsonKeys.isCompleted},
    slots:${DatabaseTables.bookingSlots}(*),
    ${JsonKeys.locationShares}:${DatabaseTables.bookingLocationShares}(*),
    company:${DatabaseTables.companies}(*, user:${DatabaseTables.users}!companies_user_id_fkey(id, name, status, profile_image_url)),
    review:${DatabaseTables.reviews}(*),
    customer:${DatabaseFunctions.customerInfo}
  ''';

  /// Fetches one page of bookings matching [filters].
  @override
  Future<({List<BookingModel> data, int total})> getPaginated({
    required int page,
    required int pageSize,
    bool? isActive,
    String? search,
    String? selectColumnsOverride,
    BookingFilters filters = const BookingFilters(),
    CustomQueryBuilder? customQuery,
  }) async {
    // The booking number and address are on the booking; guards are found by
    // name first, then matched through the booking's guard ids.
    final searchFilter = await _searchFilter(search);
    final result = await super.getPaginated(
      page: page,
      pageSize: pageSize,
      isActive: isActive,
      selectColumnsOverride: selectColumnsOverride,
      customQuery: (query) {
        if (searchFilter != null) query = query.or(searchFilter);
        final statuses = filters.statuses;
        if (statuses != null && statuses.isNotEmpty) {
          query = query.inFilter(
            JsonKeys.status,
            statuses.map((s) => s.apiValue).toList(),
          );
        }
        if (filters.isCompleted != null) {
          query = query.eq(JsonKeys.isCompleted, filters.isCompleted!);
        }
        final customerId = filters.customerId?.trim();
        if (customerId != null && customerId.isNotEmpty) {
          query = query.eq(JsonKeys.customerId, customerId);
        }
        final companyId = filters.companyId?.trim();
        if (companyId != null && companyId.isNotEmpty) {
          query = query.eq(JsonKeys.companyId, companyId);
        }
        final bodyguardId = filters.bodyguardId?.trim();
        if (bodyguardId != null && bodyguardId.isNotEmpty) {
          query = query.contains(JsonKeys.bodyguardIds, [bodyguardId]);
        }
        return customQuery?.call(query) ?? query;
      },
    );

    final enriched = await _attachBodyguards(result.data);
    return (data: enriched, total: result.total);
  }

  /// How many bookings match [filters], counted by the database.
  Future<int> count(BookingFilters filters) async {
    var query = client.from(tableName).select(JsonKeys.id);

    final statuses = filters.statuses;
    if (statuses != null && statuses.isNotEmpty) {
      query = query.inFilter(
        JsonKeys.status,
        statuses.map((s) => s.apiValue).toList(),
      );
    }
    final bodyguardId = filters.bodyguardId?.trim();
    if (bodyguardId != null && bodyguardId.isNotEmpty) {
      query = query.contains(JsonKeys.bodyguardIds, [bodyguardId]);
    }
    final companyId = filters.companyId?.trim();
    if (companyId != null && companyId.isNotEmpty) {
      query = query.eq(JsonKeys.companyId, companyId);
    }
    final customerId = filters.customerId?.trim();
    if (customerId != null && customerId.isNotEmpty) {
      query = query.eq(JsonKeys.customerId, customerId);
    }

    final response = await query.limit(1).count(CountOption.exact);
    return response.count;
  }

  /// The `or()` filter for [search]: booking number, address, a guard whose
  /// name/address matches, or a company whose name/address matches.
  Future<String?> _searchFilter(String? search) async {
    final text = search?.trim().replaceAll('"', '') ?? '';
    if (text.isEmpty) return null;
    final guardRowsFuture = client
        .from(DatabaseTables.bodyguards)
        .select(JsonKeys.id)
        .or(
          '${JsonKeys.name}.ilike."%$text%",${JsonKeys.address}.ilike."%$text%"',
        )
        .limit(200);
    final companyRowsFuture = client
        .from(DatabaseTables.companies)
        .select(JsonKeys.id)
        .or(
          '${JsonKeys.companyName}.ilike."%$text%",${JsonKeys.address}.ilike."%$text%"',
        )
        .limit(200);
    final results = await Future.wait([guardRowsFuture, companyRowsFuture]);
    final guardIds = [
      for (final row in results[0] as List<dynamic>)
        (row as Map<String, dynamic>)[JsonKeys.id] as String,
    ];
    final companyIds = [
      for (final row in results[1] as List<dynamic>)
        (row as Map<String, dynamic>)[JsonKeys.id] as String,
    ];
    return [
      buildSearchFilter(text),
      if (guardIds.isNotEmpty)
        '${JsonKeys.bodyguardIds}.ov.{${guardIds.join(',')}}',
      if (companyIds.isNotEmpty)
        '${JsonKeys.companyId}.in.(${companyIds.join(',')})',
    ].whereType<String>().join(',');
  }

  /// Fetches a single booking by [id] including its slots and customer summary.
  @override
  Future<BookingModel> getDetails(String id) async {
    final row = await client
        .from(tableName)
        .select(_selectColumns)
        .eq(JsonKeys.id, id)
        .maybeSingle();

    if (row == null) {
      throw ApiException('Booking not found. It may have been removed.');
    }

    final enriched = await _attachBodyguards([fromJson(row)]);
    return enriched.first;
  }

  Future<List<BookingModel>> _attachBodyguards(
    List<BookingModel> bookings,
  ) async {
    final guardIds = bookings.expand((b) => b.bodyguardIds).toSet().toList();
    if (guardIds.isEmpty) return bookings;

    final rows = await client
        .from(DatabaseTables.bodyguards)
        .select()
        .inFilter(JsonKeys.id, guardIds);

    final guardMap = <String, BodyGuardModel>{
      for (final row in (rows as List<dynamic>))
        (row as Map<String, dynamic>)[JsonKeys.id] as String:
            BodyGuardModel.fromJson(row),
    };

    return bookings
        .map(
          (b) => b.copyWith(
            bodyguards: b.bodyguardIds
                .map((id) => guardMap[id])
                .whereType<BodyGuardModel>()
                .toList(),
          ),
        )
        .toList();
  }

  /// Creates a booking row and its child `booking_slots` rows, returning the
  /// full persisted [BookingModel].
  Future<BookingModel> createBooking(CreateBookingRequest request) async {
    final inserted = await client
        .from(tableName)
        .insert(request.toJson())
        .select(JsonKeys.id)
        .single();

    final bookingId = inserted[JsonKeys.id] as String;

    if (request.slots.isNotEmpty) {
      final slotRows = request.slots
          .map((slot) => slot.toJson(bookingId))
          .toList();
      await client.from(DatabaseTables.bookingSlots).insert(slotRows);
    }

    return getDetails(bookingId);
  }

  /// Deletes a `PAYMENT_PENDING` booking if checkout was cancelled or failed.
  Future<void> deletePaymentPendingBooking(String bookingId) async {
    await client
        .from(tableName)
        .delete()
        .eq(JsonKeys.id, bookingId)
        .eq(JsonKeys.status, BookingStatus.paymentPending.apiValue);
  }

  /// Updates the operational [status] of a booking (and optional rejection/cancellation info).
  Future<BookingModel> updateStatus({
    required String bookingId,
    required BookingStatus status,
    String? rejectionReason,
    String? cancellationReason,
    String? cancelledBy,
  }) async {
    final updates = <String, dynamic>{
      JsonKeys.status: status.apiValue,
      if (rejectionReason != null && rejectionReason.trim().isNotEmpty)
        JsonKeys.rejectionReason: rejectionReason.trim(),
      if (cancellationReason != null && cancellationReason.trim().isNotEmpty)
        JsonKeys.cancellationReason: cancellationReason.trim(),
      if (cancelledBy != null && cancelledBy.trim().isNotEmpty)
        JsonKeys.cancelledBy: cancelledBy.trim(),
      if (status == BookingStatus.cancelled)
        JsonKeys.cancelledAt: DateTime.now().toUtc().toIso8601String(),
    };

    await client.from(tableName).update(updates).eq(JsonKeys.id, bookingId);
    return getDetails(bookingId);
  }

  /// Changes the live-location sharing of a booking.
  ///
  /// [SharedLocationStatus.pending] is the customer's request (every guard of
  /// the booking gets a row). The other statuses are the provider's answer:
  /// `approved` / `rejected` (with [reason]) for open requests, `paused` for
  /// approved ones. The database enforces who may do what.
  Future<BookingModel> updateSharedLocationStatus({
    required String bookingId,
    required SharedLocationStatus status,
    String? reason,
  }) async {
    if (status.isPending) {
      await client.rpc(
        DatabaseFunctions.requestLocationShare,
        params: {JsonKeys.pBookingId: bookingId},
      );
    } else {
      await client.rpc(
        DatabaseFunctions.respondLocationShare,
        params: {
          JsonKeys.pBookingId: bookingId,
          JsonKeys.pStatus: status.apiValue,
          JsonKeys.pReason: reason?.trim(),
        },
      );
    }
    return getDetails(bookingId);
  }

  /// A new share-location link token for [bodyguardId] on [bookingId] (company
  /// only). It replaces the guard's previous link for this booking.
  Future<String> createLocationShareLink({
    required String bookingId,
    required String bodyguardId,
  }) async {
    final token = await client.rpc(
      DatabaseFunctions.createLocationShareLink,
      params: {
        JsonKeys.pBookingId: bookingId,
        JsonKeys.pBodyguardId: bodyguardId,
      },
    );
    return token as String;
  }

  /// Token of the link family can watch [bookingId] with (customer only). The
  /// same one is returned until [stopLocationViewLink].
  Future<String> createLocationViewLink(String bookingId) async {
    final token = await client.rpc(
      DatabaseFunctions.createLocationViewLink,
      params: {JsonKeys.pBookingId: bookingId},
    );
    return token as String;
  }

  /// The family link of [bookingId] stops working (customer only).
  Future<void> stopLocationViewLink(String bookingId) => client.rpc(
    DatabaseFunctions.stopLocationViewLink,
    params: {JsonKeys.pBookingId: bookingId},
  );

  /// Live rows of `booking_location_shares` for [bookingId]: the current rows
  /// first, then every change. Cancel the subscription to stop it.
  Stream<List<BookingLocationShareModel>> watchLocationShares(
    String bookingId,
  ) {
    return client
        .from(DatabaseTables.bookingLocationShares)
        .stream(primaryKey: [JsonKeys.id])
        .eq(JsonKeys.bookingId, bookingId)
        .map((rows) => rows.map(BookingLocationShareModel.fromJson).toList());
  }

  /// Writes the signed-in guard's position to every approved, unexpired share.
  /// Returns how many were updated; 0 means nothing is shared any more.
  Future<int> pushMyLocation({
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    final updated = await client.rpc(
      DatabaseFunctions.pushMyLocation,
      params: {
        JsonKeys.pLat: latitude,
        JsonKeys.pLng: longitude,
        JsonKeys.pAccuracy: accuracy,
      },
    );
    return (updated as num?)?.toInt() ?? 0;
  }

  /// Ids of the bookings the signed-in guard is sharing: approved and not yet
  /// expired.
  Future<List<String>> getMySharingBookingIds() async {
    final rows = await client.rpc(DatabaseFunctions.mySharingBookingIds);
    return (rows as List<dynamic>).map((e) => e as String).toList();
  }

  /// Pauses every approved, unexpired share of the signed-in guard (their
  /// positions are cleared). Returns how many.
  Future<int> stopMyLocationSharing() async {
    final count = await client.rpc(DatabaseFunctions.stopMyLocationSharing);
    return (count as num?)?.toInt() ?? 0;
  }

  /// The weekly availability of one bodyguard.
  Future<List<UserAvailabilityModel>> getWeeklyAvailability(
    String bodyguardId,
  ) async {
    final row = await client
        .from(DatabaseTables.bodyguards)
        .select(
          '${JsonKeys.id}, '
          '${JsonKeys.availabilities}:'
          '${DatabaseFunctions.listingAvailabilities}(*)',
        )
        .eq(JsonKeys.id, bodyguardId)
        .maybeSingle();
    final days = row?[JsonKeys.availabilities] as List<dynamic>? ?? const [];
    return days
        .map((e) => UserAvailabilityModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// CONFIRMED slots of [bodyguardIds] between the first and last shift of
  /// [period]. Pending, rejected and cancelled bookings do not block a guard.
  Future<List<BookingSlotModel>> getBusyPeriods({
    required List<String> bodyguardIds,
    required BookingPeriod period,
  }) async {
    final shifts = period.shifts;
    return getBusyBetween(
      bodyguardIds: bodyguardIds,
      start: shifts.first.start,
      end: shifts.last.end,
    );
  }

  /// CONFIRMED slots of [bodyguardIds] that overlap [start]–[end].
  Future<List<BookingSlotModel>> getBusyBetween({
    required List<String> bodyguardIds,
    required DateTime start,
    required DateTime end,
  }) async {
    if (bodyguardIds.isEmpty) return const [];

    final rows = await client.rpc(
      DatabaseFunctions.getBusyPeriods,
      params: {
        JsonKeys.pBodyguardIds: bodyguardIds,
        JsonKeys.pStart: start.toIso8601String(),
        JsonKeys.pEnd: end.toIso8601String(),
      },
    );

    return (rows as List<dynamic>)
        .map((e) => BookingSlotModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Returns PENDING bookings sharing at least one guard and one overlapping
  /// slot with [bookingId].
  Future<List<BookingModel>> getConflictingPendingBookings(
    String bookingId,
  ) async {
    final rows = await client
        .rpc<List<Map<String, dynamic>>>(
          DatabaseFunctions.getConflictingPendingBookings,
          params: {JsonKeys.pBookingId: bookingId},
        )
        .select(_selectColumns);

    return (rows as List<dynamic>)
        .map((e) => BookingModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// PENDING bookings between the signed-in user and [userId], which blocking
  /// them rejects.
  Future<List<BookingModel>> getPendingBookingsWith(String userId) async {
    final rows = await client
        .rpc<List<Map<String, dynamic>>>(
          DatabaseFunctions.getPendingBookingsWith,
          params: {JsonKeys.pUserId: userId},
        )
        .select(_selectColumns);

    return (rows as List<dynamic>)
        .map((e) => BookingModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
