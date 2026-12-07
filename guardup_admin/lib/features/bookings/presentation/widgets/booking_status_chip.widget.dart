import 'package:flutter/material.dart';

import '/core/extensions/context.extension.dart';
import '/shared/widgets/misc/app_chip.dart';
import '../../data/models/booking.model.dart';

/// The booking's status; a confirmed booking whose slots have all ended
/// shows as "Completed" (`is_completed`).
class BookingStatusChip extends StatelessWidget {
  const BookingStatusChip({
    super.key,
    required this.booking,
    this.size = AppChipSize.small,
  });

  final BookingModel booking;
  final AppChipSize size;

  @override
  Widget build(BuildContext context) {
    if (booking.isCompleted) {
      return AppChip(
        color: context.colors.onSurfaceSecondary,
        title: 'Completed',
        icon: Icons.task_alt_rounded,
        size: size,
      );
    }
    return AppChip(
      color: booking.status.color(context),
      title: booking.status.label(),
      icon: booking.status.icon,
      size: size,
    );
  }
}
