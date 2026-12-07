import '/shared/widgets/table/table_models.dart';
import '../../data/enums/notification_type.enum.dart';

/// Filter chips of the notifications table; a chip's value is a
/// [NotificationType] (null = all).
abstract final class NotificationFilterChips {
  static List<TableFilterChip> list() => [
    (label: 'All Types', value: null),
    for (final type in NotificationType.values)
      (label: type.label, value: type),
  ];
}
