import '/shared/widgets/table/table_models.dart';
import '../../data/enums/promotion_status.enum.dart';

/// Value of an ads filter chip. "Expired" is not a status: it goes by the end
/// date.
typedef PromotionChipFilter = ({PromotionStatus? status, bool expired});

/// Filter chips of the ads table.
abstract final class PromotionFilterChips {
  static const PromotionChipFilter all = (status: null, expired: false);

  static List<TableFilterChip> list() => const [
    (label: 'All', value: all),
    (label: 'Active', value: (status: PromotionStatus.active, expired: false)),
    (label: 'Off', value: (status: PromotionStatus.deactive, expired: false)),
    (
      label: 'Suspended',
      value: (status: PromotionStatus.blocked, expired: false),
    ),
    (label: 'Expired', value: (status: null, expired: true)),
  ];
}
