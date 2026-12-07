import '/core/constants/api/json_keys.dart';
import '/shared/widgets/table/table_models.dart';

/// Filter chips of the {{entity_name.lowerCase()}} table (null = all).
abstract final class {{feature_name.pascalCase()}}FilterChips {
  /// Column the chips filter on.
  static const String column = JsonKeys.status;

  /// Add one chip per value stored in [column], e.g.
  /// `(label: status.label(), value: status.apiValue)`.
  static List<TableFilterChip> list() => const [(label: 'All', value: null)];
}
