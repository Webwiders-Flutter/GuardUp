import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/utils/validators.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import 'settings_panel.dart';

/// Bookings section: booking length, default shift hours and the reminder
/// sent before a pending booking expires.
class BookingSettingsCard extends StatelessWidget {
  final GlobalKey<FormState>? formKey;
  final TextEditingController minimumBookingHoursController;
  final TextEditingController maxBookingDaysController;
  final TextEditingController defaultStartHourController;
  final TextEditingController defaultEndHourController;
  final TextEditingController bookingExpiryReminderHoursController;
  final VoidCallback onChanged;

  const BookingSettingsCard({
    super.key,
    this.formKey,
    required this.minimumBookingHoursController,
    required this.maxBookingDaysController,
    required this.defaultStartHourController,
    required this.defaultEndHourController,
    required this.bookingExpiryReminderHoursController,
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
            icon: Icons.event_note_outlined,
            title: 'Booking Hours',
            tooltip:
                'Mobile app: the date and time picker a customer uses to book.',
            description:
                'How short and how long a booking can be, and the hours used when '
                'a bodyguard has not set a schedule.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SettingsFieldGrid(
                  children: [
                    SettingsField(
                      label: 'Minimum Booking Hours',
                      tooltip:
                          'The customer cannot pick a slot shorter than this.',
                      help: 'Shortest slot a customer can book (at least 1 hour).',
                      child: AppTextField(
                        controller: minimumBookingHoursController,
                        keyboardType: TextInputType.number,
                        inputFormatters: digitsOnly,
                        validator: (value) => Validators.number(
                          context,
                          value,
                          min: 1,
                          integerOnly: true,
                          fieldName: 'Minimum Booking Hours',
                        ),
                        decoration: const InputDecoration(
                          hintText: '1',
                          prefixIcon: Icon(Icons.timelapse_rounded),
                          suffixText: 'hrs',
                        ),
                        onChanged: (_) => onChanged(),
                      ),
                    ),
                    SettingsField(
                      label: 'Maximum Booking Days',
                      tooltip: 'The customer cannot pick an end date further from the start than this.',
                      help:
                          'Most days one booking can cover, counting the first '
                          'and the last (at least 1 day).',
                      child: AppTextField(
                        controller: maxBookingDaysController,
                        keyboardType: TextInputType.number,
                        inputFormatters: digitsOnly,
                        validator: (value) => Validators.number(
                          context,
                          value,
                          min: 1,
                          integerOnly: true,
                          fieldName: 'Maximum Booking Days',
                        ),
                        decoration: const InputDecoration(
                          hintText: '90',
                          prefixIcon: Icon(Icons.date_range_rounded),
                          suffixText: 'days',
                        ),
                        onChanged: (_) => onChanged(),
                      ),
                    ),
                  ],
                ),
                AppSpacing.xl.h,
                SettingsFieldGrid(
                  children: [
                    SettingsField(
                      label: 'Default Shift Start',
                      tooltip: 'First bookable hour in the picker for a bodyguard who has not set a schedule.',
                      help: 'Hour of the day, 0 to 23 (e.g. 10 for 10:00 AM).',
                      child: AppTextField(
                        controller: defaultStartHourController,
                        keyboardType: TextInputType.number,
                        inputFormatters: digitsOnly,
                        validator: (value) => Validators.number(
                          context,
                          value,
                          min: 0,
                          max: 23,
                          integerOnly: true,
                          fieldName: 'Default Shift Start',
                        ),
                        decoration: const InputDecoration(
                          hintText: '10',
                          prefixIcon: Icon(Icons.wb_sunny_outlined),
                          suffixText: ':00',
                        ),
                        onChanged: (_) => onChanged(),
                      ),
                    ),
                    SettingsField(
                      label: 'Default Shift End',
                      tooltip: 'Last bookable hour in the picker for a bodyguard who has not set a schedule.',
                      help:
                          'Hour of the day, 1 to 24 (e.g. 19 for 7:00 PM). Must '
                          'be after the start.',
                      child: AppTextField(
                        controller: defaultEndHourController,
                        keyboardType: TextInputType.number,
                        inputFormatters: digitsOnly,
                        validator: (value) => Validators.number(
                          context,
                          value,
                          min: 1,
                          max: 24,
                          integerOnly: true,
                          fieldName: 'Default Shift End',
                        ),
                        decoration: const InputDecoration(
                          hintText: '19',
                          prefixIcon: Icon(Icons.nightlight_outlined),
                          suffixText: ':00',
                        ),
                        onChanged: (_) => onChanged(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          AppSpacing.xl.h,
          SettingsPanel(
            icon: Icons.notifications_active_outlined,
            accent: context.colors.warning,
            title: 'Pending Booking Reminder',
            tooltip: 'A notification to the bodyguard or company that has not yet accepted a booking.',
            description:
                'A pending booking expires when its first slot starts. The '
                'Guard or Company is reminded to accept it before then.',
            child: SettingsFieldGrid(
              children: [
                SettingsField(
                  label: 'Remind Before Start',
                  tooltip: 'Controls when the "please accept this booking" notification is sent.',
                  help:
                      'Hours before the first slot to send the reminder '
                      '(0 turns it off).',
                  child: AppTextField(
                    controller: bookingExpiryReminderHoursController,
                    keyboardType: TextInputType.number,
                    inputFormatters: digitsOnly,
                    validator: (value) => Validators.number(
                      context,
                      value,
                      min: 0,
                      integerOnly: true,
                      fieldName: 'Remind Before Start',
                    ),
                    decoration: const InputDecoration(
                      hintText: '2',
                      prefixIcon: Icon(Icons.schedule_rounded),
                      suffixText: 'hrs',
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
