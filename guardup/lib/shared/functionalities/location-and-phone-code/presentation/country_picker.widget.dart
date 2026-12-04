import 'package:csc_picker_plus/model/select_status_model.dart';
import 'package:flutter/material.dart';

import '/core/extensions/number.extension.dart';
import '/shared/functionalities/location-and-phone-code/services/phone_code_picker.services.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/feedbacks/widgets/app_dialog.dart';
import '/shared/widgets/feedbacks/widgets/app_sheet.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/core/extensions/localization.extension.dart';

/// Reusable searchable list content for country selection.
class CountryPickerContent extends StatefulWidget {
  final int? selectedCountryId;

  const CountryPickerContent({super.key, this.selectedCountryId});

  static Future<Country?> showSheet({
    required BuildContext context,
    int? selectedCountryId,
  }) {
    return AppSheet.show<Country?>(
      context: context,
      child: CountryPickerContent(selectedCountryId: selectedCountryId),
    );
  }

  static Future<Country?> showDialog({
    required BuildContext context,
    int? selectedCountryId,
  }) {
    return AppDialogs.show<Country?>(
      context: context,
      child: CountryPickerContent(selectedCountryId: selectedCountryId),
    );
  }

  @override
  State<CountryPickerContent> createState() => _CountryPickerContentState();
}

class _CountryPickerContentState extends State<CountryPickerContent> {
  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<String> _queryNotifier = ValueNotifier<String>('');

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    _queryNotifier.value = _searchController.text;
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _queryNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.xs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.selectCountry,
                    style: context.textTheme.titleMedium?.bold().colour(
                      colors.onSurface,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    size: AppSpacing.xl,
                    color: colors.onSurfaceVariant,
                  ),
                  splashRadius: AppRadius.lg,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),

          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: AppTextField.search(
              controller: _searchController,
              onOutsideTap: () {},
              decoration: InputDecoration(
                hintText: context.l10n.searchCountry,
                filled: true,
                fillColor: colors.surfaceContainer,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
              ),
            ),
          ),

          Divider(height: 1, color: colors.outlineVariant),

          // Country List
          Expanded(
            child: FutureBuilder<void>(
              future: LocationPhoneCodeServices.init(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(
                    child: CircularProgressIndicator.adaptive(
                      valueColor: AlwaysStoppedAnimation(colors.primary),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return _buildError(context);
                }

                return _buildFilteredList(context);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilteredList(BuildContext context) {
    final colors = context.colors;

    return ValueListenableBuilder<String>(
      valueListenable: _queryNotifier,
      builder: (context, query, _) {
        final list = LocationPhoneCodeServices.filterCountries(query);

        if (list.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: AppSpacing.xxxl,
                  color: colors.onSurfaceVariant.withValues(alpha: 0.5),
                ),
                AppSpacing.sm.h,
                Text(
                  context.l10n.noCountriesFound,
                  style: context.textTheme.bodyMedium?.colour(
                    colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          itemCount: list.length,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          itemBuilder: (context, index) {
            final country = list[index];

            final isSelected = country.id == widget.selectedCountryId;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Material(
                color: isSelected
                    ? colors.primary.withValues(alpha: 0.08)
                    : colors.transparent,
                borderRadius: AppRadius.md.toBorderRadius,
                child: InkWell(
                  borderRadius: AppRadius.md.toBorderRadius,
                  onTap: () => Navigator.of(context).pop(country),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm + 2,
                    ),
                    child: Row(
                      children: [
                        Text(
                          country.emoji ?? '-',
                          style: const TextStyle(fontSize: 20),
                        ),
                        AppSpacing.md.w,
                        Expanded(
                          child: Text(
                            country.name ?? '-',
                            style: context.textTheme.bodyMedium
                                ?.colour(
                                  isSelected
                                      ? colors.primary
                                      : colors.onSurface,
                                )
                                .weight(
                                  isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isSelected) ...[
                          AppSpacing.sm.w,
                          Icon(
                            Icons.check_rounded,
                            size: AppSpacing.lg,
                            color: colors.primary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildError(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: AppSpacing.xxxl,
            color: colors.error,
          ),
          AppSpacing.sm.h,
          Text(
            context.l10n.unableToLoadCountries,
            style: context.textTheme.bodyMedium?.colour(
              colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
