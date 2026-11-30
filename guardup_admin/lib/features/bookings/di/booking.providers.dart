import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/providers/supabase/supabase.provider.dart';
import '/shared/states/pagination.state.dart';
import '../data/models/booking.model.dart';
import '../data/models/booking_filters.model.dart';
import '../data/repositories/booking.repository.dart';
import '../presentation/controllers/booking.controller.dart';
import '../presentation/controllers/booking_action.controller.dart';

final bookingRepositoryProvider = Provider<BookingRepository>((ref) {
  return BookingRepository(ref.watch(supabaseClientProvider));
});

/// Admin listing of bookings for one status tab (null for all), optionally
/// scoped to a customer, company or bodyguard.
final bookingControllerProvider =
    AsyncNotifierProvider.family<
      BookingController,
      PaginationState<BookingModel>,
      BookingListKey
    >(BookingController.new);

// TODO(bookings): will remove this (temporary admin cancel / delete).
/// Cancel / delete actions for the booking with the given id.
final bookingActionControllerProvider = AsyncNotifierProvider.autoDispose
    .family<BookingActionController, void, String>(BookingActionController.new);

/// One booking with its customer, company, slots and assigned bodyguards.
final bookingDetailsProvider = FutureProvider.autoDispose
    .family<BookingModel, String>((ref, bookingId) {
      return ref.read(bookingRepositoryProvider).getDetails(bookingId);
    });
