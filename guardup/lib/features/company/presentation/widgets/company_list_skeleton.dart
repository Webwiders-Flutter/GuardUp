import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/spacing.extension.dart';
import '/shared/widgets/misc/skeleton_effect.dart';
import '../../data/fixtures/company.fixtures.dart';
import 'company_card.dart';

/// Shimmer placeholder for a company list while the first page loads.
class CompanyListSkeleton extends StatelessWidget {
  final int itemCount;

  const CompanyListSkeleton({super.key, this.itemCount = 3});

  @override
  Widget build(BuildContext context) {
    final samples = companyPlaceholders;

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
              child: CompanyCard(company: samples[index % samples.length]),
            ),
          ),
        ),
      ),
    );
  }
}
