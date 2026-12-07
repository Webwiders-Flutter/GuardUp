import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/utils/validators.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import 'settings_panel.dart';

/// Documents section: when guards and companies are reminded about expiring
/// documents.
class DocumentSettingsCard extends StatelessWidget {
  final GlobalKey<FormState>? formKey;
  final TextEditingController remindExpiryBeforeController;
  final TextEditingController extendedBufferDaysController;
  final VoidCallback onChanged;

  const DocumentSettingsCard({
    super.key,
    this.formKey,
    required this.remindExpiryBeforeController,
    required this.extendedBufferDaysController,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final digitsOnly = [FilteringTextInputFormatter.digitsOnly];

    return Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsPanel(
            icon: Icons.event_available_outlined,
            title: 'Document Expiry Reminders',
            tooltip:
                'Applies to documents uploaded by bodyguards and companies.',
            description:
                'Notifications sent to guards and companies about documents '
                'that are about to expire or have expired.',
            child: SettingsFieldGrid(
              children: [
                SettingsField(
                  label: 'Remind Before Expiry',
                  tooltip: 'Reminder notifications start this many days early, and the app lets the user upload a replacement from then.',
                  help:
                      'Days before the expiry date to start sending '
                      'reminders (0 or more).',
                  child: AppTextField(
                    controller: remindExpiryBeforeController,
                    keyboardType: TextInputType.number,
                    inputFormatters: digitsOnly,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      integerOnly: true,
                      fieldName: 'Remind Before Expiry',
                    ),
                    decoration: const InputDecoration(
                      hintText: '2',
                      prefixIcon: Icon(Icons.notifications_active_outlined),
                      suffixText: 'days',
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                SettingsField(
                  label: 'Buffer Days After Expiry',
                  tooltip: 'How long reminder notifications continue after a document expires.',
                  help:
                      'Days after expiry to keep reminding the user to '
                      'resubmit (0 or more).',
                  child: AppTextField(
                    controller: extendedBufferDaysController,
                    keyboardType: TextInputType.number,
                    inputFormatters: digitsOnly,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      integerOnly: true,
                      fieldName: 'Buffer Days After Expiry',
                    ),
                    decoration: const InputDecoration(
                      hintText: '0',
                      prefixIcon: Icon(Icons.more_time_rounded),
                      suffixText: 'days',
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
                'A bodyguard with an expired document is hidden from '
                'customers from the day after it expires, even during the '
                'buffer days. The buffer days only control the reminders.',
          ),
          AppSpacing.xl.h,
        ],
      ),
    );
  }
}
