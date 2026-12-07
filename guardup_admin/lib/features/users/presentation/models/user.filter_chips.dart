import '/features/users/data/enums/user_status.enum.dart';
import '/shared/widgets/table/table_models.dart';

/// Value of an account filter chip, for users and company bodyguards.
typedef UserChipFilter = ({UserStatus? status, bool featuredOnly});

/// Filter chips of the accounts tables.
abstract final class UserFilterChips {
  static const UserChipFilter all = (status: null, featuredOnly: false);

  /// "All", one chip per status in [statuses], then "Featured" if [featured].
  static List<TableFilterChip> list({
    required List<UserStatus> statuses,
    required bool featured,
  }) => [
    (label: 'All', value: all),
    for (final status in statuses)
      (
        label: status.isPendingApproval ? 'Pending' : status.label(),
        value: (status: status, featuredOnly: false),
      ),
    if (featured)
      (
        label: 'Featured',
        value: (status: UserStatus.active, featuredOnly: true),
      ),
  ];
}
