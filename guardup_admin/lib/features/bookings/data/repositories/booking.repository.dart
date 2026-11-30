import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/error/api_exception.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/features/users/data/models/bodyguard.model.dart';
import '../enums/booking_status.enum.dart';
import '../models/booking.model.dart';
import '../models/booking_filters.model.dart';

/// Repository managing client security bookings and operational dispatches.
class BookingRepository {
  final SupabaseClient _client;

  const BookingRepository(this._client);

  static const String _selectQuery = '''
    *,
    customer:users!bookings_customer_id_fkey(id, name, email, phone_code, phone_number, role, profile_image_url),
    company:companies!bookings_company_id_fkey(id, user_id, company_name, company_phone_code, company_phone_number),
    booking_slots:booking_slots!booking_slots_booking_id_fkey(*, bodyguard:bodyguards(*))
  ''';

  /// Fetches paginated bookings with related customer, company, and scheduled slots.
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

      // Search filter across booking number and address
      if (filters?.searchQuery != null &&
          filters!.searchQuery!.trim().isNotEmpty) {
        final term = filters.searchQuery!.trim();
        query = query.or('booking_number.ilike.%$term%,address.ilike.%$term%');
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

      final booking = BookingModel.fromJson(response);

      if (booking.bodyguardIds.isNotEmpty) {
        try {
          final idsList = booking.bodyguardIds.map((id) => '"$id"').join(',');
          final guardsResponse = await _client
              .from(DatabaseTables.bodyguards)
              .select('*, company:companies(*)')
              .or('id.in.($idsList),user_id.in.($idsList)');

          final guards = (guardsResponse as List)
              .map(
                (json) => BodyguardModel.fromJson(json as Map<String, dynamic>),
              )
              .toList();

          if (guards.isNotEmpty) {
            return booking.copyWith(bodyguards: guards);
          }

          // Fallback to users table if guard record is only in users table
          final usersResponse = await _client
              .from(DatabaseTables.users)
              .select(
                'id, name, email, phone_code, phone_number, profile_image_url',
              )
              .filter('id', 'in', '($idsList)');

          final fallbackGuards = (usersResponse as List).map((u) {
            final uMap = u as Map<String, dynamic>;
            return BodyguardModel(
              id: uMap['id'] as String,
              userId: uMap['id'] as String,
              name: (uMap['name'] as String?) ?? 'Bodyguard',
              profileImageUrl: uMap['profile_image_url'] as String?,
            );
          }).toList();

          if (fallbackGuards.isNotEmpty) {
            return booking.copyWith(bodyguards: fallbackGuards);
          }
        } catch (_) {
          // Gracefully continue with base booking if extra guard query fails
        }
      }

      return booking;
    });
  }

  /// Cancels an existing booking with a mandatory reason.
  Future<BookingModel> cancelBooking(
    String id, {
    required String reason,
    required String cancelledBy,
  }) async {
    return asyncHandler(() async {
      final response = await _client
          .from(DatabaseTables.bookings)
          .update({
            JsonKeys.status: BookingStatus.cancelled.apiValue,
            JsonKeys.cancellationReason: reason.trim(),
            JsonKeys.cancelledBy: cancelledBy,
            JsonKeys.cancelledAt: DateTime.now().toUtc().toIso8601String(),
          })
          .eq(JsonKeys.id, id)
          .select(_selectQuery)
          .maybeSingle();

      if (response == null) {
        throw ApiException('Failed to cancel booking.');
      }

      return BookingModel.fromJson(response);
    });
  }

  /// Updates the lifecycle status of a booking.
  Future<BookingModel> updateStatus(String id, BookingStatus newStatus) async {
    return asyncHandler(() async {
      final response = await _client
          .from(DatabaseTables.bookings)
          .update({JsonKeys.status: newStatus.apiValue})
          .eq(JsonKeys.id, id)
          .select(_selectQuery)
          .maybeSingle();

      if (response == null) {
        throw ApiException('Failed to update booking status.');
      }

      return BookingModel.fromJson(response);
    });
  }

  /// Permanently deletes a booking record (associated booking_slots cascade).
  Future<void> deleteBooking(String id) async {
    return asyncHandler(() async {
      await _client.from(DatabaseTables.bookings).delete().eq(JsonKeys.id, id);
    });
  }
}
