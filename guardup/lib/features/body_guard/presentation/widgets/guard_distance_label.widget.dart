import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/geo_point.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/functionalities/device_location/device_location.dart';
import '/shared/models/geo_point.model.dart';
import '../../data/models/body_guard.model.dart';

/// "📍 3.2 km away": straight-line distance from [origin], or else the
/// customer's current position, to the bodyguard's service-area coordinates,
/// computed on the device. Renders nothing when either position is unknown.
class GuardDistanceLabel extends StatelessWidget {
  const GuardDistanceLabel({super.key, required this.bodyguard, this.origin});

  final BodyGuardModel bodyguard;

  /// The area the customer searched around.
  final GeoPoint? origin;

  @override
  Widget build(BuildContext context) {
    final lat = bodyguard.latitude;
    final lng = bodyguard.longitude;
    if (lat == null || lng == null) return const SizedBox.shrink();

    final from =
        origin ??
        context.select<DeviceLocationCubit, GeoPoint?>((c) => c.state.point);
    if (from == null) return const SizedBox.shrink();

    final km = from.distanceKmTo(GeoPoint(lat, lng));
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
