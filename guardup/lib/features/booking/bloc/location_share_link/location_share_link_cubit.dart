import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/booking.repository.dart';

/// A share-location link ready to send to a guard.
class GuardShareLink {
  const GuardShareLink({
    required this.bodyguardId,
    required this.bookingId,
    required this.url,
  });

  final String bodyguardId;
  final String bookingId;
  final String url;
}

/// Creates the share-location link of one company guard on a booking. Each
/// call makes a new link and replaces the guard's previous one.
class LocationShareLinkCubit extends Cubit<ApiState<GuardShareLink>> {
  LocationShareLinkCubit(this._repository, {required this._webBaseUrl})
    : super(const ApiState.initial());

  final BookingRepository _repository;
  final String _webBaseUrl;

  Future<void> create({
    required String bookingId,
    required String bodyguardId,
  }) async {
    if (state.isLoading) return;
    emit(const ApiState.loading());
    try {
      final token = await asyncHandler(
        () => _repository.createLocationShareLink(
          bookingId: bookingId,
          bodyguardId: bodyguardId,
        ),
      );
      final base = _webBaseUrl.replaceFirst(RegExp(r'/+$'), '');
      if (!isClosed) {
        emit(
          ApiState.success(
            GuardShareLink(
              bodyguardId: bodyguardId,
              bookingId: bookingId,
              url: '$base/share-location/$token',
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (!isClosed) emit(ApiState.failure(e.message, error: e));
    }
  }
}
