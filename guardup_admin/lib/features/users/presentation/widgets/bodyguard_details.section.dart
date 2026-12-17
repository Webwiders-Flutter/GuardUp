import 'package:flutter/material.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/services/launcher/app_launcher.service.dart';
import '/features/users/data/models/bodyguard.model.dart';
import '/shared/widgets/sections/app_detail_page.dart';
import '/shared/widgets/sections/app_detail_section.dart';
import '/shared/widgets/sections/app_detail_tile.dart';
import 'review.widgets.dart';

/// Service area, skills and bio of a bodyguard (self-registered or
/// company-managed).
class BodyguardDetailsSection extends StatelessWidget {
  const BodyguardDetailsSection({
    super.key,
    required this.bodyguard,
    this.services = const [],
  });

  final BodyguardModel bodyguard;

  /// Service names: the account's services for a self-registered bodyguard,
  /// the bodyguard's own for a company-managed one.
  final List<String> services;

  /// Rate, experience and rating, for the details header.
  static List<DetailStat> stats(BodyguardModel bodyguard) {
    final years = bodyguard.experienceYears ?? 0;
    final rate = bodyguard.hourlyRate ?? 0;
    final rating = bodyguard.rating ?? 0;
    return [
      (
        label: 'Hourly rate',
        value: rate > 0 ? '${rate.toUsdAmount} / hr' : 'Not set',
        icon: Icons.payments_outlined,
      ),
      (
        label: 'Experience',
        value: years > 0
            ? '$years ${years == 1 ? 'year' : 'years'}'
            : 'Under 1 year',
        icon: Icons.workspace_premium_outlined,
      ),
      (
        label: 'Rating',
        value: rating > 0
            ? '${rating.toStringAsFixed(1)} (${bodyguard.reviewCount})'
            : 'Not rated',
        icon: Icons.star_outline_rounded,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final address = bodyguard.address?.trim() ?? '';
    final qualifications = bodyguard.qualifications?.trim() ?? '';
    final bio = bodyguard.bio?.trim() ?? '';
    final languages = bodyguard.languages?.toCommaSeparatedList ?? const [];
    final certifications =
        bodyguard.certifications?.toCommaSeparatedList ?? const [];
    final latitude = bodyguard.latitude;
    final longitude = bodyguard.longitude;
    final hasMap = latitude != null && longitude != null;
    final isEmpty =
        address.isEmpty &&
        !hasMap &&
        qualifications.isEmpty &&
        bio.isEmpty &&
        services.isEmpty &&
        languages.isEmpty &&
        certifications.isEmpty;

    return AppDetailSection(
      title: 'About',
      icon: Icons.security_outlined,
      child: isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.sm,
              children: [
                if (address.isNotEmpty || hasMap)
                  AppDetailTile(
                    label: 'Service Area',
                    value: address.isNotEmpty ? address : 'Pinned on the map',
                    icon: Icons.location_on_outlined,
                    trailing: hasMap
                        ? AppDetailLink(
                            label: 'Open in Google Maps',
                            icon: Icons.map_outlined,
                            onPressed: () =>
                                AppLauncher.openGoogleMaps(latitude, longitude),
                          )
                        : null,
                  ),
                if (qualifications.isNotEmpty)
                  AppDetailTile(
                    label: 'Qualifications',
                    value: qualifications,
                    icon: Icons.school_outlined,
                    showMore: true,
                  ),
                if (bio.isNotEmpty)
                  AppDetailTile(
                    label: 'Bio',
                    value: bio,
                    icon: Icons.description_outlined,
                    showMore: true,
                    maxLines: 3,
                  ),
                if (services.isNotEmpty)
                  ProfileChipGroup(
                    title: 'Services & Specializations',
                    values: services,
                    color: colors.primary,
                  ),
                if (languages.isNotEmpty)
                  ProfileChipGroup(
                    title: 'Languages',
                    values: languages,
                    color: colors.info,
                    icon: Icons.translate_rounded,
                  ),
                if (certifications.isNotEmpty)
                  ProfileChipGroup(
                    title: 'Certifications & Licenses',
                    values: certifications,
                    color: colors.success,
                    icon: Icons.verified_outlined,
                  ),
              ],
            ),
    );
  }
}
