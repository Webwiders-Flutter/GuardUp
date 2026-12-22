import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '/core/constants/app_constants.dart';
import '/core/utils/validators.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import 'settings_panel.dart';

/// Withdrawals section: the smallest and largest balance a user can withdraw.
/// (How many requests can be open is fixed at one; see
/// [AppConstants.showMaxPendingWithdrawRequests].)
class WithdrawalSettingsCard extends StatelessWidget {
  final GlobalKey<FormState>? formKey;
  final TextEditingController minWithdrawAmountController;
  final TextEditingController maxWithdrawAmountController;
  final TextEditingController maxPendingWithdrawRequestsController;
  final VoidCallback onChanged;

  const WithdrawalSettingsCard({
    super.key,
    this.formKey,
    required this.minWithdrawAmountController,
    required this.maxWithdrawAmountController,
    required this.maxPendingWithdrawRequestsController,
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
            icon: Icons.account_balance_wallet_outlined,
            title: 'Withdrawal Requests',
            tooltip: 'Mobile app: the Withdraw sheet in the wallet of a bodyguard or company.',
            description:
                'The amount one withdrawal can ask for, and how many requests '
                'a user can have open at the same time.',
            child: SettingsFieldGrid(
              children: [
                SettingsField(
                  label: 'Minimum Withdraw Amount',
                  tooltip:
                      'A withdrawal request cannot ask for less than this.',
                  help: 'Smallest amount for one request (0 means no minimum).',
                  child: AppTextField(
                    controller: minWithdrawAmountController,
                    keyboardType: decimal,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      fieldName: 'Minimum Withdraw Amount',
                    ),
                    decoration: const InputDecoration(
                      hintText: '10.00',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                SettingsField(
                  label: 'Maximum Withdraw Amount',
                  tooltip:
                      'A withdrawal request cannot ask for more than this.',
                  help:
                      'Largest amount for one request. Must not be lower '
                      'than the minimum.',
                  child: AppTextField(
                    controller: maxWithdrawAmountController,
                    keyboardType: decimal,
                    validator: (value) {
                      final error = Validators.number(
                        context,
                        value,
                        min: 0,
                        fieldName: 'Maximum Withdraw Amount',
                      );
                      if (error != null) return error;
                      final minimum =
                          double.tryParse(
                            minWithdrawAmountController.text.trim(),
                          ) ??
                          0;
                      return double.parse(value!.trim()) < minimum
                          ? 'Cannot be lower than the minimum amount'
                          : null;
                    },
                    decoration: const InputDecoration(
                      hintText: '5000.00',
                      prefixIcon: Icon(Icons.attach_money_rounded),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                if (AppConstants.showMaxPendingWithdrawRequests)
                  SettingsField(
                    label: 'Max Open Requests',
                    tooltip:
                        'A user cannot send a new request while this many are '
                        'still waiting to be paid or rejected.',
                    help: 'Requests one user can have open at a time (at least 1).',
                    child: AppTextField(
                      controller: maxPendingWithdrawRequestsController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (value) => Validators.number(
                        context,
                        value,
                        min: 1,
                        integerOnly: true,
                        fieldName: 'Max Open Requests',
                      ),
                      decoration: const InputDecoration(
                        hintText: '1',
                        prefixIcon: Icon(Icons.pending_actions_rounded),
                      ),
                      onChanged: (_) => onChanged(),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
