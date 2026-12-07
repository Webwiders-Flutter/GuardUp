import '/features/users/data/enums/user_role.enum.dart';
import '/gen/app_localizations.dart';
import '/shared/widgets/table/table_models.dart';
import '../../data/enums/contact_us_status.enum.dart';

/// Filter chips of the support requests table; a chip's value is a
/// [ContactUsStatus], a [UserRoleType] or null (all).
abstract final class ContactUsFilterChips {
  static List<TableFilterChip> list(AppLocalizations l10n) => [
    (label: 'All', value: null),
    for (final status in ContactUsStatus.values)
      (label: status.label(l10n), value: status),
    for (final role in UserRoleType.values)
      if (!role.isAdmin) (label: role.label(l10n), value: role),
  ];
}
