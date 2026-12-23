import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/assistant_badge_kind.enum.dart';
import '../enums/assistant_page.enum.dart';

export '../enums/assistant_badge_kind.enum.dart';
export '../enums/assistant_page.enum.dart';

part 'assistant_block.model.freezed.dart';
part 'assistant_block.model.g.dart';

/// A card shown under a reply. Mirrors `Block` in
/// `supabase/functions/_shared/assistant/blocks.ts`.
///
/// Cards only show data and open pages; none of them performs an action.
@Freezed(unionKey: 'type', fallbackUnion: 'unknown')
sealed class AssistantBlock with _$AssistantBlock {
  const factory AssistantBlock.stats({
    required String title,
    required List<AssistantStat> items,
  }) = AssistantStatsBlock;

  const factory AssistantBlock.records({
    required String title,
    required List<AssistantRecord> items,

    /// All matches, which can be more than [items].
    required int total,
    AssistantDestination? destination,
  }) = AssistantRecordsBlock;

  const factory AssistantBlock.details({
    required String title,
    String? subtitle,
    AssistantBadge? badge,
    required List<AssistantField> fields,
    AssistantDestination? destination,
  }) = AssistantDetailsBlock;

  const factory AssistantBlock.link({
    required String title,
    String? description,
    required AssistantDestination destination,
  }) = AssistantLinkBlock;

  /// A warning, e.g. that the Gemini API key is not working.
  const factory AssistantBlock.notice({
    required String title,
    required String description,
    AssistantDestination? destination,
  }) = AssistantNoticeBlock;

  /// A block type this build does not know; nothing is shown for it.
  const factory AssistantBlock.unknown() = AssistantUnknownBlock;

  factory AssistantBlock.fromJson(Map<String, dynamic> json) =>
      _$AssistantBlockFromJson(json);
}

@freezed
sealed class AssistantDestination with _$AssistantDestination {
  const factory AssistantDestination({
    @JsonKey(unknownEnumValue: AssistantPage.unknown)
    required AssistantPage page,

    /// Record to open, for a user, company bodyguard, booking or report.
    String? id,

    /// Database value to preselect: a listing's status, or the policy page.
    String? status,

    /// Transaction reason to preselect on the transactions page.
    String? reason,
  }) = _AssistantDestination;

  factory AssistantDestination.fromJson(Map<String, dynamic> json) =>
      _$AssistantDestinationFromJson(json);
}

@freezed
sealed class AssistantBadge with _$AssistantBadge {
  const factory AssistantBadge({
    @JsonKey(unknownEnumValue: AssistantBadgeKind.unknown)
    required AssistantBadgeKind kind,
    required String value,
  }) = _AssistantBadge;

  factory AssistantBadge.fromJson(Map<String, dynamic> json) =>
      _$AssistantBadgeFromJson(json);
}

@freezed
sealed class AssistantStat with _$AssistantStat {
  const factory AssistantStat({
    required String label,
    required String value,
    AssistantDestination? destination,
  }) = _AssistantStat;

  factory AssistantStat.fromJson(Map<String, dynamic> json) =>
      _$AssistantStatFromJson(json);
}

@freezed
sealed class AssistantRecord with _$AssistantRecord {
  const factory AssistantRecord({
    required String title,
    String? subtitle,
    AssistantBadge? badge,
    AssistantDestination? destination,
  }) = _AssistantRecord;

  factory AssistantRecord.fromJson(Map<String, dynamic> json) =>
      _$AssistantRecordFromJson(json);
}

@freezed
sealed class AssistantField with _$AssistantField {
  const factory AssistantField({required String label, required String value}) =
      _AssistantField;

  factory AssistantField.fromJson(Map<String, dynamic> json) =>
      _$AssistantFieldFromJson(json);
}
