final class ApiEndpoints {
  ApiEndpoints._();
  static const String googlePlacesAutocomplete =
      'https://maps.googleapis.com/maps/api/place/autocomplete/json';
  static const String googlePlaceDetails =
      'https://maps.googleapis.com/maps/api/place/details/json';
  static const String nominatimSearch =
      'https://nominatim.openstreetmap.org/search';
  static const String nominatimReverse =
      'https://nominatim.openstreetmap.org/reverse';
  static const String googleGeocode =
      'https://maps.googleapis.com/maps/api/geocode/json';

  /// Google Geolocation API (network / IP based position).
  static const String googleGeolocate =
      'https://www.googleapis.com/geolocation/v1/geolocate';
}
