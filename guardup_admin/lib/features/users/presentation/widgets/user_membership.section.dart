import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/extensions/datetime.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/user_membership.extension.dart';
import '/features/users/di/users.providers.dart';
import '/shared/widgets/sections/app_detail_section.dart';

/// The membership plan a user currently has (read-only). Hidden while loading,
/// on error, and when the user has no active membership.
class UserMembershipSection extends ConsumerWidget {
  const UserMembershipSection({super.key, required this.userId});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membership = ref
        .watch(userCurrentMembershipProvider(userId))
        .asData
        ?.value;
    if (membership == null) return const SizedBox.shrink();

    final plan = membership.snapshotPlan;

    return AppDetailSection(
      title: 'Membership',
      icon: Icons.workspace_premium_outlined,
      items: [
        (
          label: 'Plan',
          value: plan?.name ?? 'Unknown plan',
          icon: Icons.card_membership_outlined,
        ),
        (
          label: 'Booking Discount',
          value: plan?.discountLabel,
          icon: Icons.local_offer_outlined,
        ),
        (
          label: 'Amount Paid',
          value: membership.amount.toUsdAmount,
          icon: Icons.payments_outlined,
        ),
        (
          label: 'Started',
          value: membership.startDate.ddMMMMyyyy,
          icon: Icons.event_available_outlined,
        ),
        (
          label: 'Valid Until',
          value: membership.endDate.ddMMMMyyyy,
          icon: Icons.event_busy_outlined,
        ),
      ],
    );
  }
}
