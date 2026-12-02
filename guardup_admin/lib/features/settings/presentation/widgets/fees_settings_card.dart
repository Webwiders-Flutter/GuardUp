import 'package:flutter/material.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/utils/validators.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import 'settings_panel.dart';

/// Fees & Taxes section: platform fees, admin commission and tax.
class FeesSettingsCard extends StatelessWidget {
  final GlobalKey<FormState>? formKey;
  final TextEditingController bodyguardFeeController;
  final TextEditingController companyFeeController;
  final TextEditingController adminCommissionPercentageController;
  final TextEditingController taxPercentageController;
  final VoidCallback onChanged;

  const FeesSettingsCard({
    super.key,
    this.formKey,
    required this.bodyguardFeeController,
    required this.companyFeeController,
    required this.adminCommissionPercentageController,
    required this.taxPercentageController,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    const decimal = TextInputType.numberWithOptions(decimal: true);

    return Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsPanel(
            icon: Icons.payments_outlined,
            title: 'Platform Fees',
            description: 'Flat fee GuardUp charges on each booking.',
            child: SettingsFieldGrid(
              children: [
                SettingsField(
                  label: 'Bodyguard Platform Fee',
                  help:
                      'Charged on each booking with an independent bodyguard.',
                  child: AppTextField(
                    controller: bodyguardFeeController,
                    keyboardType: decimal,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      fieldName: 'Bodyguard Platform Fee',
                    ),
                    decoration: const InputDecoration(
                      hintText: '0.00',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                SettingsField(
                  label: 'Security Company Fee',
                  help: 'Charged on each booking with a security company.',
                  child: AppTextField(
                    controller: companyFeeController,
                    keyboardType: decimal,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      fieldName: 'Security Company Fee',
                    ),
                    decoration: const InputDecoration(
                      hintText: '0.00',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.xl.h,
          SettingsPanel(
            icon: Icons.percent_rounded,
            accent: context.colors.secondary,
            title: 'Commission & Tax',
            description: 'Percentages applied to the booking amount.',
            child: SettingsFieldGrid(
              children: [
                SettingsField(
                  label: 'Admin Commission',
                  help: 'Share of each booking kept by GuardUp (0 to 100%).',
                  child: AppTextField(
                    controller: adminCommissionPercentageController,
                    keyboardType: decimal,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      max: 100,
                      fieldName: 'Admin Commission',
                    ),
                    decoration: const InputDecoration(
                      hintText: '0.00',
                      prefixIcon: Icon(Icons.percent_rounded),
                      suffixText: '%',
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                SettingsField(
                  label: 'Tax / GST',
                  help: 'Tax added to the booking total (0 to 100%).',
                  child: AppTextField(
                    controller: taxPercentageController,
                    keyboardType: decimal,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      max: 100,
                      fieldName: 'Tax / GST',
                    ),
                    decoration: const InputDecoration(
                      hintText: '0.00',
                      prefixIcon: Icon(Icons.account_balance_outlined),
                      suffixText: '%',
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.lg.h,
          const SettingsNote(
            text:
                'Changes apply to new bookings only. Existing bookings keep the '
                'price they were booked at.',
          ),
          AppSpacing.xl.h,
        ],
      ),
    );
  }
}
