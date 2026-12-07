import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/models/geo_point.model.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_address_picker_sheet.dart';

/// Search field for a service area: opens [AppAddressPickerSheet] and returns
/// the chosen place with its coordinates ([GeoPlace]), so bodyguards can be
/// sorted nearest-first from it. Shows a clear button once an area is set.
/// With [isLocked] the area is read-only (no picker, no clear button).
class ServiceAreaSearchField extends StatelessWidget {
  const ServiceAreaSearchField({
    super.key,
    required this.value,
    required this.onChanged,
    this.isLocked = false,
  });

  final GeoPlace? value;
  final bool isLocked;

  /// `null` when cleared.
  final ValueChanged<GeoPlace?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final place = await AppAddressPickerSheet.show(context);
    if (place == null || !context.mounted) return;

    final lat = place.latitude;
    final lng = place.longitude;
    if (lat == null || lng == null) {
      AppSnackbar.error(context.l10n.placeHasNoCoordinates);
      return;
    }
    onChanged(GeoPlace(label: place.description, point: GeoPoint(lat, lng)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final area = value;

    return Semantics(
      button: true,
      label: context.l10n.searchByLocationOrAddress,
      value: area?.label,
      child: QuickContainer(
        w: double.infinity,
        px: AppSpacing.md,
        py: AppSpacing.sm,
        borderRadius: AppRadius.md.toBorderRadius,
        color: colors.surface,
        border: Border.all(
          color: area != null ? colors.primary : colors.borderColor,
        ),
        onTap: isLocked ? null : () => _pick(context),
        child: Row(
          children: [
            Icon(
              Icons.location_on,
              color: colors.primary,
              size: AppSizes.iconSmd,
            ),
            AppSpacing.sm.w,
            Expanded(
              child: Text(
                area?.label ?? context.l10n.searchByLocationOrAddress,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.bodyMedium?.colour(
                  area != null ? colors.onSurface : colors.onSurfaceVariant,
                ),
              ),
            ),
            AppSpacing.xs.w,
            if (isLocked)
              Icon(
                Icons.lock_outline_rounded,
                size: AppSizes.iconSm,
                color: colors.onSurfaceVariant,
              )
            else if (area != null)
              Semantics(
                button: true,
                label: context.l10n.clear,
                child: QuickContainer(
                  shape: QuickContainerShape.circle,
                  p: AppSpacing.xxs,
                  onTap: () => onChanged(null),
                  child: Icon(
                    Icons.close_rounded,
                    size: AppSizes.iconSm,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
