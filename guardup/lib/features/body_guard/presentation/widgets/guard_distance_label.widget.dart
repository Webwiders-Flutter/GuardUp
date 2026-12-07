import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/geo_point.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/customer/bloc/customer_location/customer_location_cubit.dart';
import '/shared/models/geo_point.model.dart';
import '../../data/models/body_guard.model.dart';

/// "📍 3.2 km away": straight-line distance from the customer's current
/// position to the bodyguard's service-area coordinates, computed on the
/// device. Renders nothing when either position is unknown.
class GuardDistanceLabel extends StatelessWidget {
  const GuardDistanceLabel({super.key, required this.bodyguard});

  final BodyGuardModel bodyguard;

  @override
  Widget build(BuildContext context) {
    final lat = bodyguard.latitude;
    final lng = bodyguard.longitude;
    if (lat == null || lng == null) return const SizedBox.shrink();

    final origin = context.select<CustomerLocationCubit, GeoPoint?>(
      (c) => c.state.point,
    );
    if (origin == null) return const SizedBox.shrink();

    final km = origin.distanceKmTo(GeoPoint(lat, lng));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.location_on_outlined,
          size: AppSizes.iconXs,
          color: context.colors.onSurfaceVariant,
        ),
        AppSpacing.xxs.w,
        Text(
          context.l10n.distanceKmAway(km.toDistanceKmText),
          style: context.textTheme.labelMedium?.regular().colour(
            context.colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
