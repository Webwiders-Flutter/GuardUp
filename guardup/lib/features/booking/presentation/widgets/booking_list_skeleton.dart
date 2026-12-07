import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/spacing.extension.dart';
import '/features/auth/data/enums/user_role.enum.dart';
import '/shared/widgets/misc/skeleton_effect.dart';
import '../../data/fixtures/booking.fixtures.dart';
import 'booking_card.widget.dart';

/// Shimmer placeholder for a booking list while the first page loads.
class BookingListSkeleton extends StatelessWidget {
  const BookingListSkeleton({
    super.key,
    this.itemCount = 3,
    this.role = UserRole.customer,
  });

  final int itemCount;
  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final samples = bookingFixtures;

    return Skeletonizer(
      effect: SkeletonEffect.adaptiveShimmer(context),
      enabled: true,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: List.generate(
            itemCount,
            (index) => Padding(
              padding: index == itemCount - 1
                  ? EdgeInsets.zero
                  : AppSpacing.md.bPadding,
              child: BookingCard(
                booking: samples[index % samples.length],
                role: role,
                noAction: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
