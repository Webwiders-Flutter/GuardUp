import 'package:freezed_annotation/freezed_annotation.dart';

/// What a `public.saved` row points at (`public.saved_reference_type`).
enum SavedReferenceType {
  /// `reference_id` is a `public.bodyguards.id`.
  @JsonValue('GUARD')
  guard('GUARD'),

  /// `reference_id` is a `public.companies.id`.
  @JsonValue('COMPANY')
  company('COMPANY');

  const SavedReferenceType(this.apiValue);

  /// Value stored in the database.
  final String apiValue;

  bool get isGuard => this == SavedReferenceType.guard;
  bool get isCompany => this == SavedReferenceType.company;
}
