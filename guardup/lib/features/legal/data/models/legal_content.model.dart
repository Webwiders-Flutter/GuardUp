import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/content_type.enum.dart';

part 'legal_content.model.freezed.dart';
part 'legal_content.model.g.dart';

/// Represents a single legal clause or policy section card.
@freezed
abstract class LegalClause with _$LegalClause {
  const factory LegalClause({
    required String clauseNumber,
    required String tag,
    required String title,
    required String content,
  }) = _LegalClause;

  factory LegalClause.fromJson(Map<String, dynamic> json) =>
      _$LegalClauseFromJson(json);
}

/// Data model representing a legal document or governance policy.
@freezed
abstract class LegalContentModel with _$LegalContentModel {
  const factory LegalContentModel({
    required String id,
    required ContentType contentType,
    required String title,
    String? subtitle,
    String? headerDescription,
    @Default([]) List<LegalClause> clauses,
    required String contentHtml,
    DateTime? updatedAt,
  }) = _LegalContentModel;

  factory LegalContentModel.fromJson(Map<String, dynamic> json) =>
      _$LegalContentModelFromJson(json);
}
