/// State of a family tracking link, from `location_view_info`.
enum LocationViewLinkState {
  /// Someone is sharing. A guard may still have no position.
  active('active'),

  /// Nobody is sharing right now, but the booking is still on.
  paused('paused'),

  /// The booking is over or was cancelled.
  ended('ended'),

  /// Unknown link, or the customer stopped it.
  invalid('invalid');

  final String apiValue;

  const LocationViewLinkState(this.apiValue);

  /// Unknown values are [invalid]: an unknown state must not show anything.
  static LocationViewLinkState fromApi(Object? value) => values.firstWhere(
    (state) => state.apiValue == value,
    orElse: () => LocationViewLinkState.invalid,
  );

  /// Nothing will change any more, so the page can stop asking.
  bool get isFinal => this == ended || this == invalid;
}
