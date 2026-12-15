import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:guardup/core/extensions/number.extension.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/functionalities/device_location/device_location.dart';
import '/shared/models/geo_point.model.dart';
import '/shared/widgets/inputs/app_address_picker_sheet.dart';
import '/shared/widgets/inputs/app_text_field.dart';

/// Shared booking address/location picker field backed by [AppAddressPickerSheet].
///
/// While [controller] is empty it is filled with the current place (device
/// position, else the network position) as soon as one is found, so a place
/// the user picked first is never replaced.
class BookingLocationField extends StatelessWidget {
  final TextEditingController controller;
  final void Function(String address, double? latitude, double? longitude)?
  onLocationSelected;

  const BookingLocationField({
    super.key,
    required this.controller,
    this.onLocationSelected,
  });

  Future<void> _pickLocation(BuildContext context) async {
    final place = await AppAddressPickerSheet.show(context);
    if (place == null) return;
    controller.text = place.description;
    onLocationSelected?.call(
      place.description,
      place.latitude,
      place.longitude,
    );
  }

  void _autofill(GeoPlace? place) {
    if (place == null || controller.text.trim().isNotEmpty) return;
    controller.text = place.label;
    onLocationSelected?.call(
      place.label,
      place.point.latitude,
      place.point.longitude,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<CurrentPlaceCubit>()..resolve(),
      child: BlocListener<CurrentPlaceCubit, GeoPlace?>(
        listener: (_, place) => _autofill(place),
        child: _buildField(context),
      ),
    );
  }

  Widget _buildField(BuildContext context) {
    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.md,
      radius: AppRadius.lg,
      color: context.colors.onPrimary,
      borderColor: context.colors.borderColor.withValues(alpha: 0.5),
      borderWidth: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${context.l10n.bookingLocation} *',
            style: context.textTheme.labelMedium
                ?.bold()
                .copyWith(letterSpacing: 0.8)
                .colour(context.colors.onSurfaceVariant),
          ),
          AppSpacing.sm.h,
          AppTextField(
            controller: controller,
            readOnly: true,
            onTap: () => _pickLocation(context),
            decoration: InputDecoration(
              hintText: context.l10n.searchBookingLocation,
              fillColor: context.colors.surface,
              focusedBorder: OutlineInputBorder(
                borderSide: BorderSide(color: context.colors.primary),
                borderRadius: AppRadius.xl.toBorderRadius,
              ),
              enabledBorder: OutlineInputBorder(
                borderSide: BorderSide(color: context.colors.borderColor),
                borderRadius: AppRadius.xl.toBorderRadius,
              ),

              suffixIcon: Icon(
                Icons.location_searching_rounded,
                color: context.colors.primary,
                size: AppSizes.iconSm,
              ),
            ),
            style: context.textTheme.bodyMedium?.colour(
              context.colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
