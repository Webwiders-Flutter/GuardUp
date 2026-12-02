import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/core/utils/validators.dart';
import '/shared/widgets/inputs/app_input_label.dart';
import '/shared/widgets/inputs/app_text_field.dart';

/// Card for managing Core platform settings & maintenance mode.
class CoreSettingsCard extends StatelessWidget {
  final GlobalKey<FormState>? formKey;
  final TextEditingController titleController;
  final TextEditingController messageController;
  final TextEditingController remindExpiryBeforeController;
  final TextEditingController extendedBufferDaysController;
  final TextEditingController bookingExpiryReminderHoursController;
  final ValueNotifier<bool> isUnderMaintenanceNotifier;
  final VoidCallback onChanged;

  const CoreSettingsCard({
    super.key,
    this.formKey,
    required this.titleController,
    required this.messageController,
    required this.remindExpiryBeforeController,
    required this.extendedBufferDaysController,
    required this.bookingExpiryReminderHoursController,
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
          // ── Card 1: Maintenance Mode Controls ──
          QuickContainer(
            p: AppSpacing.xl,
            radius: AppRadius.lg,
            color: colors.surface,
            border: Border.all(
              color: colors.borderLight.withValues(alpha: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: colors.warning.withValues(alpha: 0.12),
                        borderRadius: AppRadius.mdRadius,
                      ),
                      child: Icon(
                        Icons.health_and_safety_outlined,
                        size: AppSpacing.xl,
                        color: colors.warning,
                      ),
                    ),
                    AppSpacing.md.w,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'System Maintenance Mode',
                            style: context.textTheme.titleMedium?.semiBold(),
                          ),
                          AppSpacing.xs.h,
                          Text(
                            'Temporarily restrict client mobile app access during database migrations or infrastructure maintenance.',
                            style: context.textTheme.bodySmall?.colour(
                              colors.onSurfaceSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppSpacing.md.w,
                    // Adaptive Switch
                    ValueListenableBuilder<bool>(
                      valueListenable: isUnderMaintenanceNotifier,
                      builder: (context, isUnderMaintenance, _) {
                        return Transform.scale(
                          scale: 0.7,
                          child: Switch.adaptive(
                            value: isUnderMaintenance,
                            activeTrackColor: colors.warning,
                            onChanged: (val) {
                              isUnderMaintenanceNotifier.value = val;
                              onChanged();
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ),
                AppSpacing.xl.h,

                // Form fields
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppFieldLabel(
                      text: 'Maintenance Screen Title',
                      isRequired: true,
                    ),
                    AppSpacing.xs.h,
                    AppTextField(
                      controller: titleController,
                      validator: (value) => Validators.required(
                        context,
                        value,
                        fieldName: 'Maintenance Screen Title',
                      ),
                      decoration: const InputDecoration(
                        hintText: 'e.g. App Under Maintenance',
                        prefixIcon: Icon(Icons.title_rounded),
                      ),
                      onChanged: (_) => onChanged(),
                    ),

                    AppSpacing.lg.h,

                    const AppFieldLabel(
                      text: 'Maintenance Message / User Notice',
                      isRequired: true,
                    ),
                    AppSpacing.xs.h,
                    AppTextField(
                      controller: messageController,
                      maxLines: 3,
                      validator: (value) => Validators.required(
                        context,
                        value,
                        fieldName: 'Maintenance Message',
                      ),
                      decoration: const InputDecoration(
                        hintText: 'e.g. We are currently upgrading our systems. Please check back shortly.',
                        prefixIcon: Icon(Icons.announcement_outlined),
                      ),
                      onChanged: (_) => onChanged(),
                    ),
                  ],
                ),
              ],
            ),
          ),

          AppSpacing.xl.h,

          // ── Card 2: Document Expiry & Compliance ──
          QuickContainer(
            p: AppSpacing.xl,
            radius: AppRadius.lg,
            color: colors.surface,
            border: Border.all(
              color: colors.borderLight.withValues(alpha: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.12),
                        borderRadius: AppRadius.mdRadius,
                      ),
                      child: Icon(
                        Icons.event_available_outlined,
                        size: AppSpacing.xl,
                        color: colors.primary,
                      ),
                    ),
                    AppSpacing.md.w,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Document Expiry & Compliance',
                            style: context.textTheme.titleMedium?.semiBold(),
                          ),
                          AppSpacing.xs.h,
                          Text(
                            'Configure how early users are reminded before document expiry and the grace buffer after expiry.',
                            style: context.textTheme.bodySmall?.colour(
                              colors.onSurfaceSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                AppSpacing.xl.h,
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxWidth < 600;

                    final remindField = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppFieldLabel(
                          text: 'Remind Expiry Before (Days)',
                          isRequired: true,
                        ),
                        AppSpacing.xs.h,
                        AppTextField(
                          controller: remindExpiryBeforeController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          validator: (value) => Validators.number(
                            context,
                            value,
                            min: 0,
                            integerOnly: true,
                            fieldName: 'Remind Expiry Before',
                          ),
                          decoration: const InputDecoration(
                            hintText: '2',
                            prefixIcon: Icon(
                              Icons.notifications_active_outlined,
                            ),
                            suffixText: 'days',
                          ),
                          onChanged: (_) => onChanged(),
                        ),
                        AppSpacing.xs.h,
                        Text(
                          'Days before document expiry to send reminder notifications (0 or more).',
                          style: context.textTheme.bodySmall
                              ?.size(11.5)
                              .colour(colors.onSurfaceSecondary),
                        ),
                      ],
                    );

                    final bufferField = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const AppFieldLabel(
                          text: 'Extended Buffer Days',
                          isRequired: true,
                        ),
                        AppSpacing.xs.h,
                        AppTextField(
                          controller: extendedBufferDaysController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          validator: (value) => Validators.number(
                            context,
                            value,
                            min: 0,
                            integerOnly: true,
                            fieldName: 'Extended Buffer Days',
                          ),
                          decoration: const InputDecoration(
                            hintText: '0',
                            prefixIcon: Icon(Icons.more_time_rounded),
                            suffixText: 'days',
                          ),
                          onChanged: (_) => onChanged(),
                        ),
                        AppSpacing.xs.h,
                        Text(
                          'Grace period in days after document expiry before restricting access (0 or more).',
                          style: context.textTheme.bodySmall
                              ?.size(11.5)
                              .colour(colors.onSurfaceSecondary),
                        ),
                      ],
                    );

                    if (isCompact) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [remindField, AppSpacing.lg.h, bufferField],
                      );
                    }

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: remindField),
                        AppSpacing.xl.w,
                        Expanded(child: bufferField),
                      ],
                    );
                  },
                ),
                AppSpacing.xl.h,

                // Booking Expiry Reminder (Hours)
                const AppFieldLabel(
                  text: 'Booking Expiry Reminder (Hours)',
                  isRequired: true,
                ),
                AppSpacing.xs.h,
                AppTextField(
                  controller: bookingExpiryReminderHoursController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (value) => Validators.number(
                    context,
                    value,
                    min: 0,
                    integerOnly: true,
                    fieldName: 'Booking Expiry Reminder (Hours)',
                  ),
                  decoration: const InputDecoration(
                    hintText: '2',
                    prefixIcon: Icon(Icons.schedule_rounded),
                    suffixText: 'hrs',
                  ),
                  onChanged: (_) => onChanged(),
                ),
                AppSpacing.xs.h,
                Text(
                  'Hours before a pending booking\'s earliest slot to remind the provider before it expires (0 to disable).',
                  style: context.textTheme.bodySmall
                      ?.size(11.5)
                      .colour(colors.onSurfaceSecondary),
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
