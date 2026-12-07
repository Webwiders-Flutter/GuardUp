import '/features/users/data/enums/user_role.enum.dart';
import '/shared/widgets/table/table_models.dart';

/// Filter chips of the document types table; a chip's value is a
/// [UserRoleType] (null = all).
abstract final class DocumentTypeFilterChips {
  static List<TableFilterChip> list() => [
    (label: 'All', value: null),
    for (final role in UserRoleType.platformRoles)
      (label: role.label(), value: role),
  ];
}
