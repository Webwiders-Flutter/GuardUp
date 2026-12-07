import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/utils/validators.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import 'settings_panel.dart';

/// Fees & Taxes section: registration fees, ad pricing, hourly rate limits,
/// admin commission and tax.
class FeesSettingsCard extends StatelessWidget {
  final GlobalKey<FormState>? formKey;
  final TextEditingController bodyguardFeeController;
  final TextEditingController companyFeeController;
  final TextEditingController adFeeController;
  final TextEditingController adDurationDaysController;
  final TextEditingController minimumHourlyRateController;
  final TextEditingController maximumHourlyRateController;
  final TextEditingController adminCommissionPercentageController;
  final TextEditingController taxPercentageController;
  final VoidCallback onChanged;

  const FeesSettingsCard({
    super.key,
    this.formKey,
    required this.bodyguardFeeController,
    required this.companyFeeController,
    required this.adFeeController,
    required this.adDurationDaysController,
    required this.minimumHourlyRateController,
    required this.maximumHourlyRateController,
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
            title: 'Registration Fees',
            tooltip: 'Mobile app: the Registration Fee screen shown after a bodyguard or company uploads documents.',
            description: 'One-time fee paid when signing up.',
            child: SettingsFieldGrid(
              children: [
                SettingsField(
                  label: 'Bodyguard Registration Fee',
                  tooltip: 'Shown to a bodyguard on the Registration Fee screen during sign-up. Not part of booking prices.',
                  help: 'Paid once by an independent bodyguard.',
                  child: AppTextField(
                    controller: bodyguardFeeController,
                    keyboardType: decimal,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      fieldName: 'Bodyguard Registration Fee',
                    ),
                    decoration: const InputDecoration(
                      hintText: '0.00',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                SettingsField(
                  label: 'Company Registration Fee',
                  tooltip: 'Shown to a security company on the Registration Fee screen during sign-up. Not part of booking prices.',
                  help: 'Paid once by a security company.',
                  child: AppTextField(
                    controller: companyFeeController,
                    keyboardType: decimal,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      fieldName: 'Company Registration Fee',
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
            icon: Icons.campaign_outlined,
            title: 'Ads & Promotions',
            tooltip: 'Used when a security company applies for an ad.',
            description: 'Price of one ad and how long it runs.',
            child: SettingsFieldGrid(
              children: [
                SettingsField(
                  label: 'Ad Fee',
                  tooltip: 'Charged to a company for each ad. Ads already created keep their amount.',
                  help: 'Paid by a company for one ad.',
                  child: AppTextField(
                    controller: adFeeController,
                    keyboardType: decimal,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      fieldName: 'Ad Fee',
                    ),
                    decoration: const InputDecoration(
                      hintText: '0.00',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                SettingsField(
                  label: 'Ad Duration',
                  tooltip: 'Sets the end date of a new ad. Ads already created keep their dates.',
                  help: 'Days one ad runs (at least 1).',
                  child: AppTextField(
                    controller: adDurationDaysController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 1,
                      integerOnly: true,
                      fieldName: 'Ad Duration',
                    ),
                    decoration: const InputDecoration(
                      hintText: '7',
                      prefixIcon: Icon(Icons.date_range_rounded),
                      suffixText: 'days',
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.xl.h,
          SettingsPanel(
            icon: Icons.price_change_outlined,
            title: 'Hourly Rate Limits',
            tooltip: 'Mobile app: checked when a bodyguard or company enters or edits a bodyguard\'s hourly rate.',
            description: 'The range a bodyguard\'s hourly rate must fall in.',
            child: SettingsFieldGrid(
              children: [
                SettingsField(
                  label: 'Minimum Hourly Rate',
                  tooltip: 'Bodyguards and companies cannot save an hourly rate below this. Rates already saved are not changed.',
                  help: 'Lowest rate allowed (0 means no minimum).',
                  child: AppTextField(
                    controller: minimumHourlyRateController,
                    keyboardType: decimal,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      fieldName: 'Minimum Hourly Rate',
                    ),
                    decoration: const InputDecoration(
                      hintText: '0.00',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                      suffixText: '/ hr',
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                SettingsField(
                  label: 'Maximum Hourly Rate',
                  tooltip: 'Bodyguards and companies cannot save an hourly rate above this. Rates already saved are not changed.',
                  help: 'Highest rate allowed (0 means no maximum).',
                  child: AppTextField(
                    controller: maximumHourlyRateController,
                    keyboardType: decimal,
                    validator: (value) {
                      final error = Validators.number(
                        context,
                        value,
                        min: 0,
                        fieldName: 'Maximum Hourly Rate',
                      );
                      if (error != null) return error;

                      final maximum = double.parse(value!.trim());
                      final minimum =
                          double.tryParse(
                            minimumHourlyRateController.text.trim(),
                          ) ??
                          0;
                      return maximum > 0 && maximum < minimum
                          ? 'Cannot be lower than the minimum rate'
                          : null;
                    },
                    decoration: const InputDecoration(
                      hintText: '0.00',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                      suffixText: '/ hr',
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
            tooltip: 'Used to price each new booking made by a customer.',
            description: 'Percentages applied to the booking amount.',
            child: SettingsFieldGrid(
              children: [
                SettingsField(
                  label: 'Admin Commission',
                  tooltip: 'Saved on each new booking as GuardUp\'s share. It is not added to the customer\'s total.',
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
                  tooltip: 'Added to the customer\'s total when they book a bodyguard or company.',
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
                'Commission and tax changes apply to new bookings only. Existing '
                'bookings keep the price they were booked at.',
          ),
          AppSpacing.xl.h,
        ],
      ),
    );
  }
}
