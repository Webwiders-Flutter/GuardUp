import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/features/body_guard/body_guard.dart';
import '/features/company/company.dart';
import '/shared/widgets/booking/booking_location_field.widget.dart';
import '/features/booking/data/models/booking_period.model.dart';
import '/features/settings/settings.dart';
import '/shared/widgets/booking/booking_period_picker.widget.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/app_appbar.dart';
import 'company_guard_selection.screen.dart';

/// Step 1 of company booking: choose the period and service location.
class CompanyBookingScreen extends StatefulWidget {
  static const route = '/company-booking';

  final CompanyModel? company;
  final BodyGuardModel? initialBodyguard;

  const CompanyBookingScreen({super.key, this.company, this.initialBodyguard});

  @override
  State<CompanyBookingScreen> createState() => _CompanyBookingScreenState();
}

class _CompanyBookingScreenState extends State<CompanyBookingScreen> {
  final _addressController = TextEditingController();
  final _periodNotifier = ValueNotifier<BookingPeriod?>(null);

  double? _selectedLatitude;
  double? _selectedLongitude;

  @override
  void dispose() {
    _addressController.dispose();
    _periodNotifier.dispose();
    super.dispose();
  }

  Future<void> _handleNext() async {
    final period = _periodNotifier.value;
    if (period == null) {
      AppSnackbar.error(context.l10n.selectBookingPeriod);
      return;
    }
    final address = _addressController.text.trim();
    if (address.isEmpty) {
      AppSnackbar.error(context.l10n.pleaseSelectBookingLocation);
      return;
    }

    final booked = await context.push<bool>(
      CompanyGuardSelectionScreen.route,
      extra: CompanyGuardSelectionArgs(
        company: widget.company,
        period: period,
        address: address,
        latitude: _selectedLatitude,
        longitude: _selectedLongitude,
        initialBodyguard: widget.initialBodyguard,
      ),
    );
    if (booked == true && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppAppBar.transparent(
        title: context.l10n.companyProfile,
        showBackIcon: true,
        alignTitle: AlignTitle.right,
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding:
              context.horizontalEdgeInsets +
              const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.md),
          child: AppButton(
            text: context.l10n.next,
            type: ButtonType.primary,
            trailing: Icon(
              Icons.arrow_forward_rounded,
              size: AppSizes.iconSm,
              color: context.colors.onPrimary,
            ),
            onPressed: _handleNext,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.company != null) ...[
                CompanyCard(company: widget.company!),
                AppSpacing.xl.h,
              ],
              BookingPeriodPicker(
                periodNotifier: _periodNotifier,
                minimumHours: context.select<AdminSettingsCubit, int>(
                  (c) => c.settings.minimumBookingHours,
                ),
              ),
              AppSpacing.lg.h,
              BookingLocationField(
                controller: _addressController,
                onLocationSelected: (_, lat, lng) {
                  _selectedLatitude = lat;
                  _selectedLongitude = lng;
                },
              ),
              AppSpacing.xl.h,
            ],
          ),
        ),
      ),
    );
  }
}
