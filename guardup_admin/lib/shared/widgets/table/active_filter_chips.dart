import 'table_models.dart';

/// Filter chips of a table filtered by an `is_active` flag; a chip's value is
/// that flag (null = all).
abstract final class ActiveFilterChips {
  static List<TableFilterChip> list() => const [
    (label: 'All', value: null),
    (label: 'Active', value: true),
    (label: 'Inactive', value: false),
  ];
}
