/// Order of a bodyguard listing (`BodyguardFilters.sort`).
///
/// Not a database enum: maps to PostgREST `order` in `BodyguardRepository`.
/// Distances use the computed field `distance_km`, measured from
/// `BodyguardFilters.origin`; without an origin they are unknown and the
/// distance step has no effect.
enum BodyguardSort {
  /// Newest first (`created_at desc`): rosters and admin-style lists.
  newest,

  /// Customer default: featured first, then highest rating, then nearest.
  recommended,

  /// Nearest service area first (then featured, then rating). Used when the
  /// customer searches around a chosen area.
  nearest;

  bool get usesDistance => this != newest;
}
