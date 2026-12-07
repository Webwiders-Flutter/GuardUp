import '/features/users/data/enums/user_role.enum.dart';
import '/gen/app_localizations.dart';
import '/shared/widgets/table/table_models.dart';

/// Filter chips of the FAQ table; a chip's value is a [UserRoleType]
/// (null = all).
abstract final class FaqFilterChips {
  static List<TableFilterChip> list(AppLocalizations l10n) => [
    (label: 'All', value: null),
    for (final role in UserRoleType.values)
      if (!role.isAdmin) (label: role.label(l10n), value: role),
  ];
}
