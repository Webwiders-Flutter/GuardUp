import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/extensions/admin_settings.extension.dart';
import '/core/extensions/number.extension.dart';
import '/features/settings/settings.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/auth/data/enums/gender_type.enum.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_address_picker_sheet.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/selection/selection.dart';
import '../../../bloc/guard_profile/guard_profile_bloc.dart';
import '/core/extensions/localization.extension.dart';

typedef KeyDetailsUpdatedCallback = void Function({
  String? name,
  GenderType? gender,
  int? experienceYears,
  num? hourlyRate,
  String? languages,
  String? certifications,
  String? qualifications,
  String? address,
  double? latitude,
  double? longitude,
});

/// Modal bottom sheet for viewing and updating key bodyguard operational details.
class EditKeyDetailsSheet extends StatefulWidget {
  final String name;
  final GenderType? gender;
  final int experienceYears;
  final num hourlyRate;
  final String address;
  final double? latitude;
  final double? longitude;
  final String languages;
  final String certifications;
  final String qualifications;
  final KeyDetailsUpdatedCallback? onKeyDetailsUpdated;

  const EditKeyDetailsSheet({
    super.key,
    this.name = '',
    this.gender,
    required this.experienceYears,
    required this.hourlyRate,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.languages,
    required this.certifications,
    this.qualifications = '',
    this.onKeyDetailsUpdated,
  });

  static Future<void> show(
    BuildContext context, {
    GuardProfileBloc? bloc,
    String name = '',
    GenderType? gender,
    required int experienceYears,
    required num hourlyRate,
    required String address,
    required double? latitude,
    required double? longitude,
    required String languages,
    required String certifications,
    String qualifications = '',
    KeyDetailsUpdatedCallback? onKeyDetailsUpdated,
  }) {
    final profileBloc = bloc ?? context.read<GuardProfileBloc>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => BlocProvider.value(
        value: profileBloc,
        child: EditKeyDetailsSheet(
          name: name,
          gender: gender,
          experienceYears: experienceYears,
          hourlyRate: hourlyRate,
          address: address,
          latitude: latitude,
          longitude: longitude,
          languages: languages,
          certifications: certifications,
          qualifications: qualifications,
          onKeyDetailsUpdated: onKeyDetailsUpdated,
        ),
      ),
    );
  }

  @override
  State<EditKeyDetailsSheet> createState() => _EditKeyDetailsSheetState();
}

class _EditKeyDetailsSheetState extends State<EditKeyDetailsSheet> {
  final _rateFormKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final SelectionController<GenderType> _genderController;
  late final TextEditingController _expController;
  late final TextEditingController _rateController;
  late final TextEditingController _addressController;
  late final TextEditingController _languagesController;
  late final TextEditingController _certificationsController;
  late final TextEditingController _qualificationsController;

  double? _selectedLat;
  double? _selectedLng;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.name);
    _genderController = SelectionController<GenderType>.single(
      initial: widget.gender,
    );
    _expController = TextEditingController(
      text: widget.experienceYears > 0 ? widget.experienceYears.toString() : '',
    );
    _rateController = TextEditingController(
      text: widget.hourlyRate > 0 ? widget.hourlyRate.toRateInput : '',
    );
    _addressController = TextEditingController(text: widget.address);
    _languagesController = TextEditingController(text: widget.languages);
    _certificationsController = TextEditingController(
      text: widget.certifications,
    );
    _qualificationsController = TextEditingController(
      text: widget.qualifications,
    );
    _selectedLat = widget.latitude;
    _selectedLng = widget.longitude;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _genderController.dispose();
    _expController.dispose();
    _rateController.dispose();
    _addressController.dispose();
    _languagesController.dispose();
    _certificationsController.dispose();
    _qualificationsController.dispose();
    super.dispose();
  }

  void _handleSave() {
    final rateError = context
        .read<AdminSettingsCubit>()
        .settings
        .validateHourlyRate(context, _rateController.text);
    if (!(_rateFormKey.currentState?.validate() ?? false)) {
      // The field can be scrolled out of view above the Save button.
      if (rateError != null) AppSnackbar.error(rateError);
      return;
    }

    final exp = int.tryParse(_expController.text.trim()) ?? 0;
    final rate = num.tryParse(_rateController.text.trim()) ?? 0;
    context.read<GuardProfileBloc>().add(
      GuardProfileKeyDetailsSaved(
        name: _nameController.text.trim(),
        gender: _genderController.selectedItem,
        experienceYears: exp,
        hourlyRate: rate,
        address: _addressController.text.trim(),
        latitude: _selectedLat,
        longitude: _selectedLng,
        languages: _languagesController.text.trim(),
        certifications: _certificationsController.text.trim(),
        qualifications: _qualificationsController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<GuardProfileBloc, GuardProfileState>(
      listenWhen: (prev, curr) => prev.editStatus != curr.editStatus,
      listener: (context, state) {
        if (state.editStatus.isSuccess &&
            state.editStatus.dataOrNull == GuardProfileEditKind.keyDetails) {
          widget.onKeyDetailsUpdated?.call(
            name: _nameController.text.trim(),
            gender: _genderController.selectedItem,
            experienceYears: int.tryParse(_expController.text.trim()) ?? 0,
            hourlyRate: num.tryParse(_rateController.text.trim()) ?? 0,
            languages: _languagesController.text.trim(),
            certifications: _certificationsController.text.trim(),
            qualifications: _qualificationsController.text.trim(),
            address: _addressController.text.trim(),
            latitude: _selectedLat,
            longitude: _selectedLng,
          );
          Navigator.pop(context);
          AppSnackbar.success(context.l10n.keyDetailsUpdatedSuccessfully);
        } else if (state.editStatus.isFailure) {
          AppSnackbar.error(
            context.apiErrorText(
              state.editStatus.errorOrNull,
              fallback: context.l10n.failedToUpdateDetails,
            ),
          );
        }
      },
      buildWhen: (prev, curr) => prev.editStatus != curr.editStatus,
      builder: (context, state) {
        final isSaving = state.editStatus.isLoading;
        final adminSettings = context.watch<AdminSettingsCubit>().settings;
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            top: AppSpacing.lg,
            bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.colors.outlineVariant,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                ),
                AppSpacing.md.h,
                Text(
                  context.l10n.editKeyDetails,
                  style: context.textTheme.titleMedium?.bold().colour(
                    context.colors.onSurface,
                  ),
                ),
                AppSpacing.xs.h,
                Text(
                  context.l10n.updateYourOperationalRatesExperienceLocation,
                  style: context.textTheme.bodySmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
                AppSpacing.lg.h,

                // Name
                Text(
                  context.l10n.fullName,
                  style: context.textTheme.labelMedium?.semiBold(),
                ),
                AppSpacing.xs.h,
                AppTextField(
                  controller: _nameController,
                  decoration: InputDecoration(hintText: context.l10n.fullName),
                ),
                AppSpacing.md.h,

                // Gender
                Text(
                  context.l10n.genderLabel,
                  style: context.textTheme.labelMedium?.semiBold(),
                ),
                AppSpacing.xs.h,
                Row(
                  children: GenderType.values.map((gender) {
                    return Expanded(
                      child: Padding(
                        padding: gender == GenderType.values.first
                            ? EdgeInsets.zero
                            : AppSpacing.sm.lPadding,
                        child: AppSelectableChip<GenderType>(
                          controller: _genderController,
                          value: gender,
                          label: gender.label(context.l10n),
                          icon: gender.icon,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                AppSpacing.md.h,

                // 1. Experience Years
                Text(
                  context.l10n.experienceYears,
                  style: context.textTheme.labelMedium?.semiBold(),
                ),
                AppSpacing.xs.h,
                AppTextField(
                  controller: _expController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: context.l10n.experienceYearsHint,
                  ),
                ),
                AppSpacing.md.h,

                // 2. Hourly Rate
                Text(
                  'Hourly Rate (\$/hr)',
                  style: context.textTheme.labelMedium?.semiBold(),
                ),
                AppSpacing.xs.h,
                Form(
                  key: _rateFormKey,
                  child: AppTextField(
                    controller: _rateController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      hintText: context.l10n.hourlyRateHint,
                      helperText: adminSettings.hourlyRateLimitText(
                        context.l10n,
                      ),
                    ),
                    validator: (value) =>
                        adminSettings.validateHourlyRate(context, value),
                  ),
                ),
                AppSpacing.md.h,

                // 3. Service Area Location (Google Places API)
                Text(
                  context.l10n.serviceAreaLocation,
                  style: context.textTheme.labelMedium?.semiBold(),
                ),
                AppSpacing.xs.h,
                AppTextField(
                  controller: _addressController,
                  readOnly: true,
                  onTap: () async {
                    final place = await AppAddressPickerSheet.show(context);
                    if (place != null && mounted) {
                      setState(() {
                        _addressController.text = place.description;
                        _selectedLat = place.latitude;
                        _selectedLng = place.longitude;
                      });
                    }
                  },
                  decoration: InputDecoration(
                    hintText: context.l10n.searchPreferredServiceArea,
                    suffixIcon: Icon(
                      Icons.location_searching_rounded,
                      color: context.colors.primary,
                      size: AppSizes.iconSm,
                    ),
                  ),
                ),
                AppSpacing.md.h,

                // 4. Languages
                Text(
                  context.l10n.languages,
                  style: context.textTheme.labelMedium?.semiBold(),
                ),
                AppSpacing.xs.h,
                AppTextField(
                  controller: _languagesController,
                  decoration: InputDecoration(
                    hintText: context.l10n.eGEnglishFrenchSpanish,
                  ),
                ),
                AppSpacing.md.h,

                // 5. Certifications
                Text(
                  context.l10n.certifications,
                  style: context.textTheme.labelMedium?.semiBold(),
                ),
                AppSpacing.xs.h,
                AppTextField(
                  controller: _certificationsController,
                  decoration: InputDecoration(
                    hintText: context.l10n.eGCprFirstAidClose,
                  ),
                ),
                AppSpacing.md.h,

                // 6. Qualifications
                Text(
                  context.l10n.qualifications,
                  style: context.textTheme.labelMedium?.semiBold(),
                ),
                AppSpacing.xs.h,
                AppTextField(
                  controller: _qualificationsController,
                  decoration: InputDecoration(
                    hintText: context.l10n.eGCertifiedCloseProtectionEx,
                  ),
                ),
                AppSpacing.xl.h,

                // Save Button
                AppButton(
                  text: isSaving
                      ? context.l10n.saving
                      : context.l10n.saveDetails,
                  isLoading: isSaving,
                  onPressed: isSaving ? null : _handleSave,
                ),
                AppSpacing.md.h,
              ],
            ),
          ),
        );
      },
    );
  }
}
