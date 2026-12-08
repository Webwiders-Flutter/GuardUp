import 'package:flutter/material.dart';

import '/shared/widgets/misc/app_chip.dart';
import '../../data/enums/user_report_status.enum.dart';

class UserReportStatusChip extends StatelessWidget {
  const UserReportStatusChip({super.key, required this.status});

  final UserReportStatus status;

  @override
  Widget build(BuildContext context) {
    return AppChip(
      color: status.color(context),
      title: status.label(),
      icon: status.icon,
      size: AppChipSize.small,
    );
  }
}
