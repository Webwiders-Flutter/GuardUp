import 'package:equatable/equatable.dart';

import '/features/auth/data/enums/gender_type.enum.dart';
import '/features/auth/data/enums/user_status.enum.dart';
import '/features/booking/booking.dart';
import '/shared/models/geo_point.model.dart';
import '../enums/bodyguard_availability_status.enum.dart';
import '../enums/bodyguard_ownership.enum.dart';
import '../enums/bodyguard_sort.enum.dart';

const _sentinel = Object();

/// Filters for bodyguard listings (`BodyguardRepository.getPaginated`).
///
/// Every field is optional; `null` (or an empty list) means "no filter".
/// `copyWith` uses a sentinel so a filter can be cleared back to `null`.
class BodyguardFilters extends Equatable {
  const BodyguardFilters({
    this.statuses,
    this.ownership,
    this.companyIds,
    this.availability,
    this.minHourlyRate,
    this.maxHourlyRate,
    this.minRating,
    this.serviceIds,
    this.area,
    this.origin,
    this.sort = BodyguardSort.newest,
    this.gender,
    this.excludeExpiredDocuments = false,
    this.savedOnly = false,
    this.excludeBlocked = false,
    this.period,
  });

  /// What customers browse: ACTIVE solo guards (registered without a company)
  /// with no expired documents, featured → rating → nearest (set [origin] to
  /// the customer's location).
  /// Company-managed guards are reached through their company.
  static const customerDefault = BodyguardFilters(
    statuses: [UserStatus.active],
    excludeExpiredDocuments: true,
    excludeBlocked: true,
    sort: BodyguardSort.recommended,
    // availability: BodyguardAvailabilityStatus.available,
  );

  /// "My Guards": the bodyguards the signed-in customer saved, solo or
  /// company-managed, among those customers can book.
  static const myGuards = BodyguardFilters(
    statuses: [UserStatus.active],
    excludeExpiredDocuments: true,
    savedOnly: true,
    excludeBlocked: true,
  );

  /// Only these verification statuses (`bodyguards.status`).
  final List<UserStatus>? statuses;

  /// Solo (`company_id IS NULL`) or company-managed (`user_id IS NULL`).
  final BodyguardOwnership? ownership;

  /// Bodyguards of any of these companies (`bodyguards.company_id`).
  final List<String>? companyIds;

  /// Only bodyguards with this availability today (`user_availabilities`).
  final BodyguardAvailabilityStatus? availability;

  /// `bodyguards.hourly_rate >= minHourlyRate`.
  final double? minHourlyRate;

  /// `bodyguards.hourly_rate <= maxHourlyRate`.
  final double? maxHourlyRate;

  /// `bodyguards.rating >= minRating`.
  final double? minRating;

  /// Bodyguards offering at least one of these services (`services.id`).
  final List<String>? serviceIds;

  /// Service area the customer searched around. Not a filter: sets
  /// [origin] to its point and [sort] to [BodyguardSort.nearest]
  /// (see [withArea]).
  final GeoPlace? area;

  /// Where distances (`distance_km`) are measured from: [area] when chosen,
  /// otherwise the customer's current location. Sent as the
  /// `x-search-origin` header, not as a filter.
  final GeoPoint? origin;

  final BodyguardSort sort;

  /// Bodyguards matching this gender (`bodyguards.gender`).
  final GenderType? gender;

  /// Excludes bodyguards with any already-expired document (`has_expired_documents = false`).
  final bool excludeExpiredDocuments;

  /// Only bodyguards the signed-in customer saved (`is_saved = true`).
  final bool savedOnly;

  /// Excludes guards the signed-in user has blocked or been blocked by, for a
  /// company's guard through the company (`is_blocked_for_me = false`). The
  /// slot search applies this itself, whatever the value.
  final bool excludeBlocked;

  /// Only bodyguards available for every scheduled slot in this list.
  final BookingPeriod? period;

  bool get hasActiveFilters =>
      (statuses?.isNotEmpty ?? false) ||
      ownership != null ||
      (companyIds?.isNotEmpty ?? false) ||
      availability != null ||
      minHourlyRate != null ||
      maxHourlyRate != null ||
      minRating != null ||
      (serviceIds?.isNotEmpty ?? false) ||
      area != null ||
      gender != null ||
      excludeExpiredDocuments ||
      savedOnly ||
      excludeBlocked ||
      period != null;

  /// Whether the user has applied any search/filter criteria beyond the
  /// screen's baseline defaults (used to show the active filter dot).
  bool hasUserFilters({
    bool ignoreCompany = false,
    bool ignoreArea = false,
    BodyguardAvailabilityStatus? baselineAvailability,
  }) =>
      (!ignoreCompany && (companyIds?.isNotEmpty ?? false)) ||
      (availability != null && availability != baselineAvailability) ||
      minHourlyRate != null ||
      maxHourlyRate != null ||
      minRating != null ||
      (serviceIds?.isNotEmpty ?? false) ||
      (!ignoreArea && area != null) ||
      gender != null;

  /// Searches around [place]: nearest service area first, measured from it.
  /// `null` clears the area and goes back to [BodyguardSort.recommended]
  /// (the caller sets [origin] back to the customer's location).
  BodyguardFilters withArea(GeoPlace? place) => place == null
      ? copyWith(area: null, origin: null, sort: BodyguardSort.recommended)
      : copyWith(area: place, origin: place.point, sort: BodyguardSort.nearest);

  BodyguardFilters copyWith({
    Object? statuses = _sentinel,
    Object? ownership = _sentinel,
    Object? companyIds = _sentinel,
    Object? availability = _sentinel,
    Object? minHourlyRate = _sentinel,
    Object? maxHourlyRate = _sentinel,
    Object? minRating = _sentinel,
    Object? serviceIds = _sentinel,
    Object? area = _sentinel,
    Object? origin = _sentinel,
    BodyguardSort? sort,
    Object? gender = _sentinel,
    bool? excludeExpiredDocuments,
    bool? savedOnly,
    bool? excludeBlocked,
    Object? period = _sentinel,
  }) {
    return BodyguardFilters(
      statuses: identical(statuses, _sentinel)
          ? this.statuses
          : statuses as List<UserStatus>?,
      ownership: identical(ownership, _sentinel)
          ? this.ownership
          : ownership as BodyguardOwnership?,
      companyIds: identical(companyIds, _sentinel)
          ? this.companyIds
          : companyIds as List<String>?,
      availability: identical(availability, _sentinel)
          ? this.availability
          : availability as BodyguardAvailabilityStatus?,
      minHourlyRate: identical(minHourlyRate, _sentinel)
          ? this.minHourlyRate
          : minHourlyRate as double?,
      maxHourlyRate: identical(maxHourlyRate, _sentinel)
          ? this.maxHourlyRate
          : maxHourlyRate as double?,
      minRating: identical(minRating, _sentinel)
          ? this.minRating
          : minRating as double?,
      serviceIds: identical(serviceIds, _sentinel)
          ? this.serviceIds
          : serviceIds as List<String>?,
      area: identical(area, _sentinel) ? this.area : area as GeoPlace?,
      origin: identical(origin, _sentinel) ? this.origin : origin as GeoPoint?,
      sort: sort ?? this.sort,
      gender: identical(gender, _sentinel)
          ? this.gender
          : gender as GenderType?,
      excludeExpiredDocuments:
          excludeExpiredDocuments ?? this.excludeExpiredDocuments,
      savedOnly: savedOnly ?? this.savedOnly,
      excludeBlocked: excludeBlocked ?? this.excludeBlocked,
      period: identical(period, _sentinel)
          ? this.period
          : period as BookingPeriod?,
    );
  }

  @override
  List<Object?> get props => [
    statuses,
    ownership,
    companyIds,
    availability,
    minHourlyRate,
    maxHourlyRate,
    minRating,
    serviceIds,
    area,
    origin,
    sort,
    gender,
    excludeExpiredDocuments,
    savedOnly,
    excludeBlocked,
    period,
  ];
}
