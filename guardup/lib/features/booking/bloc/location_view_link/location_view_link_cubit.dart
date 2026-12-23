import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/booking.repository.dart';

/// Result of a change to a booking's view link.
class LocationViewLink {
  const LocationViewLink({this.url});

  /// The link to send to family; `null` after it was stopped.
  final String? url;
}

/// The customer's link that lets family watch a booking's live location in a
/// browser. Sharing again gives the same link until it is stopped.
class LocationViewLinkCubit extends Cubit<ApiState<LocationViewLink>> {
  LocationViewLinkCubit(this._repository, {required this._webBaseUrl})
    : super(const ApiState.initial());

  final BookingRepository _repository;
  final String _webBaseUrl;

  Future<void> share(String bookingId) => _run(() async {
    final token = await _repository.createLocationViewLink(bookingId);
    final base = _webBaseUrl.replaceFirst(RegExp(r'/+$'), '');
    return LocationViewLink(url: '$base/track/$token');
  });

  Future<void> stop(String bookingId) => _run(() async {
    await _repository.stopLocationViewLink(bookingId);
    return const LocationViewLink();
  });

  Future<void> _run(Future<LocationViewLink> Function() action) async {
    if (state.isLoading) return;
    emit(const ApiState.loading());
    try {
      final link = await asyncHandler(action);
      if (!isClosed) emit(ApiState.success(link));
    } on ApiException catch (e) {
      if (!isClosed) emit(ApiState.failure(e.message, error: e));
    }
  }
}
