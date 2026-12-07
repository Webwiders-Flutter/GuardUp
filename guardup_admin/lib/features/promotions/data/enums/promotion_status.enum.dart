import 'package:freezed_annotation/freezed_annotation.dart';

/// `public.promotion_status`.
enum PromotionStatus {
  @JsonValue('ACTIVE')
  active('ACTIVE'),

  /// Switched off by the company.
  @JsonValue('DEACTIVE')
  deactive('DEACTIVE'),

  /// Suspended by an admin; the company cannot change it.
  @JsonValue('BLOCKED')
  blocked('BLOCKED');

  const PromotionStatus(this.apiValue);

  /// Value stored in the database.
  final String apiValue;

  /// Parses a `promotion_status` value; null for an unknown or missing one.
  static PromotionStatus? fromApi(String? value) {
    final normalized = value?.trim().toUpperCase();
    for (final status in PromotionStatus.values) {
      if (status.apiValue == normalized) return status;
    }
    return null;
  }

  bool get isActive => this == PromotionStatus.active;
  bool get isBlocked => this == PromotionStatus.blocked;
}
