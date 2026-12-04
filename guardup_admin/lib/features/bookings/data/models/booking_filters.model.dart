import 'package:flutter/foundation.dart';

import '../enums/booking_party.enum.dart';
import '../enums/booking_status.enum.dart';

/// Scopes the bookings listing to one customer, company or bodyguard. Passed
/// as the route `extra` of [BookingsManagementScreen] from a user's details.
@immutable
class BookingPartyFilter {
  const BookingPartyFilter({
    required this.party,
    required this.id,
    required this.name,
  });

  final BookingParty party;

  /// `users.id` (customer), `companies.id` (company) or `bodyguards.id`
  /// (bodyguard). See [BookingParty].
  final String id;

  /// Shown on the active-filter chip.
  final String name;

  @override
  bool operator ==(Object other) =>
      other is BookingPartyFilter &&
      other.party == party &&
      other.id == id &&
      other.name == name;

  @override
  int get hashCode => Object.hash(party, id, name);
}

/// Key of one bookings listing: a status tab (null = all statuses),
/// optionally scoped to one party.
typedef BookingListKey = ({BookingStatus? status, BookingPartyFilter? party});

/// Everything [BookingRepository.getPaginated] filters on.
@immutable
class BookingFilters {
  const BookingFilters({this.status, this.party, this.search});

  final BookingStatus? status;
  final BookingPartyFilter? party;

  /// Matched against the booking number and the address.
  final String? search;
}
