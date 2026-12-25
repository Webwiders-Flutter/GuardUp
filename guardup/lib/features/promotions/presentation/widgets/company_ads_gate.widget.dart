import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/state/api_state.dart';
import '/features/settings/bloc/admin_settings_cubit.dart';
import '/features/settings/data/models/admin_settings.model.dart';

/// Shows [child] only while the admin shows company ads
/// (`admin_settings.show_company_ad`); takes no space otherwise.
class CompanyAdsGate extends StatelessWidget {
  const CompanyAdsGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AdminSettingsCubit, ApiState<AdminSettingsModel>>(
      builder: (context, _) =>
          context.read<AdminSettingsCubit>().settings.showCompanyAd
          ? child
          : const SizedBox.shrink(),
    );
  }
}
