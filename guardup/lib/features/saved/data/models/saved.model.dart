import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/saved_reference_type.enum.dart';

part 'saved.model.freezed.dart';
part 'saved.model.g.dart';

/// One row of `public.saved`: a bodyguard or company a customer saved.
@freezed
abstract class SavedModel with _$SavedModel {
  const factory SavedModel({
    required String id,
    required String customerId,
    required String referenceId,
    @Default(SavedReferenceType.guard)
    @JsonKey(unknownEnumValue: SavedReferenceType.guard)
    SavedReferenceType referenceType,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _SavedModel;

  factory SavedModel.fromJson(Map<String, dynamic> json) =>
      _$SavedModelFromJson(json);
}
