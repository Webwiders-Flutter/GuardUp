import 'package:flutter/material.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/utils/validators.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import 'settings_panel.dart';

/// Maintenance section: turns maintenance mode on and sets the screen shown
/// to app users while it is on.
class MaintenanceSettingsCard extends StatelessWidget {
  final GlobalKey<FormState>? formKey;
  final TextEditingController titleController;
  final TextEditingController messageController;
  final ValueNotifier<bool> isUnderMaintenanceNotifier;
  final VoidCallback onChanged;

  const MaintenanceSettingsCard({
    super.key,
    this.formKey,
    required this.titleController,
    required this.messageController,
    required this.isUnderMaintenanceNotifier,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Form(
      key: formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsPanel(
            icon: Icons.health_and_safety_outlined,
            accent: colors.warning,
            title: 'Maintenance Mode',
            tooltip: 'Mobile app: blocks all customers, bodyguards and companies while switched on.',
            description:
                'While on, the mobile apps show the maintenance screen below '
                'instead of the app.',
            trailing: ValueListenableBuilder<bool>(
              valueListenable: isUnderMaintenanceNotifier,
              builder: (context, isUnderMaintenance, _) => Switch.adaptive(
                value: isUnderMaintenance,
                activeTrackColor: colors.warning,
                onChanged: (value) {
                  isUnderMaintenanceNotifier.value = value;
                  onChanged();
                },
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SettingsField(
                  label: 'Screen Title',
                  tooltip: 'Heading on the mobile app\'s maintenance screen.',
                  help: 'Heading shown on the maintenance screen.',
                  child: AppTextField(
                    controller: titleController,
                    validator: (value) => Validators.required(
                      context,
                      value,
                      fieldName: 'Screen Title',
                    ),
                    decoration: const InputDecoration(
                      hintText: 'e.g. App Under Maintenance',
                      prefixIcon: Icon(Icons.title_rounded),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                AppSpacing.lg.h,
                SettingsField(
                  label: 'Message',
                  tooltip: 'Body text on the mobile app\'s maintenance screen.',
                  help: 'Text shown under the heading.',
                  child: AppTextField(
                    controller: messageController,
                    maxLines: 3,
                    validator: (value) => Validators.required(
                      context,
                      value,
                      fieldName: 'Message',
                    ),
                    decoration: const InputDecoration(
                      hintText:
                          'e.g. We are upgrading our systems. Please check '
                          'back shortly.',
                      prefixIcon: Icon(Icons.announcement_outlined),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
              ],
            ),
          ),
          AppSpacing.xl.h,
        ],
      ),
    );
  }
}
