/// State of a share-location link, from `location_share_info`.
enum LocationShareLinkState {
  /// The link works: the booking is confirmed and sharing is approved.
  active('active'),

  /// The link used to work: sharing was paused, the booking ended or was
  /// cancelled.
  ended('ended'),

  /// Unknown, replaced or revoked link.
  invalid('invalid');

  final String apiValue;

  const LocationShareLinkState(this.apiValue);

  /// Unknown values are [invalid]: an unknown state must not allow sharing.
  static LocationShareLinkState fromApi(Object? value) => values.firstWhere(
    (state) => state.apiValue == value,
    orElse: () => LocationShareLinkState.invalid,
  );
}
