import '/shared/widgets/table/table_models.dart';
import '../../data/enums/booking_status.enum.dart';

/// Filter chips of the bookings table; a chip's value is its [BookingStatus]
/// (null = all).
abstract final class BookingFilterChips {
  static List<TableFilterChip> list() => [
    (label: 'All', value: null),
    for (final status in BookingStatus.values)
      (label: status.label(), value: status),
  ];
}
