/// Custom request headers read by database functions (`request.headers`).
final class ApiHeaders {
  const ApiHeaders._();

  /// `<lat>,<lng>` the computed field `distance_km(public.bodyguards)`
  /// measures from.
  static const String searchOrigin = 'x-search-origin';
}
