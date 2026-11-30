import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/providers/supabase/supabase.provider.dart';
import '/shared/states/pagination.state.dart';
import '../data/enums/booking_status.enum.dart';
import '../data/models/booking.model.dart';
import '../data/repositories/booking.repository.dart';
import '../presentation/controllers/booking.controller.dart';

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  return BookingRepository(ref.watch(supabaseClientProvider));
});

/// Bookings listing provider, optionally filtered by status (null for All).
final bookingControllerProvider =
    AsyncNotifierProvider.family<
      BookingController,
      PaginationState<BookingModel>,
      BookingStatus?
    >(BookingController.new);

/// Provider fetching full booking details by ID.
final bookingDetailsProvider = FutureProvider.autoDispose
    .family<BookingModel?, String>((ref, bookingId) {
      return ref.read(bookingRepositoryProvider).getDetails(bookingId);
    });
