import 'package:freezed_annotation/freezed_annotation.dart';

/// `public.promotion_status`.
enum PromotionStatus {
  @JsonValue('ACTIVE')
  active('ACTIVE'),

  /// Switched off by the company.
  @JsonValue('DEACTIVE')
  deactive('DEACTIVE'),

  /// Taken down by an admin; the company cannot change it.
  @JsonValue('BLOCKED')
  blocked('BLOCKED');

  const PromotionStatus(this.apiValue);

  /// Value stored in the database.
  final String apiValue;

  bool get isActive => this == PromotionStatus.active;
  bool get isBlocked => this == PromotionStatus.blocked;
}
