import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/services/geocoding/current_place.service.dart';
import '/shared/models/geo_point.model.dart';

/// The device's current place (address + coordinates), for pre-filling a
/// location field. `null` until [resolve] finds one; it uses the device
/// position and falls back to the network (IP) position. A place without an
/// address is not used.
class CurrentPlaceCubit extends Cubit<GeoPlace?> {
  CurrentPlaceCubit(this._service) : super(null);

  final CurrentPlaceService _service;

  Future<void> resolve() async {
    final place = await _service.resolve();
    if (isClosed || place == null || place.label.trim().isEmpty) return;
    emit(place);
  }
}
