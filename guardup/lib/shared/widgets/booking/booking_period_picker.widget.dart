import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/booking/data/models/booking_period.model.dart';

typedef _Draft = ({
  DateTime? startDate,
  TimeOfDay? startTime,
  DateTime? endDate,
  TimeOfDay? endTime,
});

/// A date range and the hours worked every day of it. [periodNotifier] holds
/// the booking only while all four make a valid one, otherwise `null`.
class BookingPeriodPicker extends StatefulWidget {
  const BookingPeriodPicker({
    super.key,
    required this.periodNotifier,
    this.minimumHours = 1,
  });

  final ValueNotifier<BookingPeriod?> periodNotifier;

  /// Fewest hours a day can be booked for.
  final int minimumHours;

  @override
  State<BookingPeriodPicker> createState() => _BookingPeriodPickerState();
}

class _BookingPeriodPickerState extends State<BookingPeriodPicker> {
  late final ValueNotifier<_Draft> _draft;

  @override
  void initState() {
    super.initState();
    final period = widget.periodNotifier.value;
    _draft = ValueNotifier((
      startDate: period?.startDate,
      startTime: period == null
          ? null
          : TimeOfDay(hour: period.startHour, minute: period.startMinute),
      endDate: period?.endDate,
      endTime: period == null
          ? null
          : TimeOfDay(hour: period.endHour, minute: period.endMinute),
    ));
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  static DateTime? _at(DateTime? date, TimeOfDay? time) =>
      date == null || time == null
      ? null
      : DateTime(date.year, date.month, date.day, time.hour, time.minute);

  static BookingPeriod? _periodOf(_Draft draft) {
    final (:startDate, :startTime, :endDate, :endTime) = draft;
    if (startDate == null ||
        startTime == null ||
        endDate == null ||
        endTime == null) {
      return null;
    }
    return BookingPeriod(
      startDate: startDate,
      endDate: endDate,
      startHour: startTime.hour,
      startMinute: startTime.minute,
      endHour: endTime.hour,
      endMinute: endTime.minute,
    );
  }

  String? _error(_Draft draft) {
    final start = _at(draft.startDate, draft.startTime);
    if (start != null && !start.isAfter(DateTime.now())) {
      return context.l10n.periodStartInPast;
    }
    final startTime = draft.startTime;
    final endTime = draft.endTime;
    if (startTime != null && endTime != null) {
      final minutes = BookingPeriod.minutesBetween(
        startTime.hour,
        startTime.minute,
        endTime.hour,
        endTime.minute,
      );
      if (minutes == 0) return context.l10n.dailyTimesEqual;
      if (minutes < widget.minimumHours * 60) {
        return context.l10n.dailyHoursBelowMinimum(widget.minimumHours);
      }
    }
    final period = _periodOf(draft);
    if (period != null && period.dayCount > BookingPeriod.maxDays) {
      return context.l10n.periodTooLong(BookingPeriod.maxDays);
    }
    return null;
  }

  void _update(_Draft draft) {
    _draft.value = draft;
    widget.periodNotifier.value = _error(draft) == null
        ? _periodOf(draft)
        : null;
  }

  Future<DateTime?> _pickDate(DateTime? current, {DateTime? from}) {
    final first = from ?? DateTime.now().startOfDay;
    final initial = current == null || current.isBefore(first)
        ? first
        : current;
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
  }

  Future<TimeOfDay?> _pickTime(String title, TimeOfDay? current) =>
      showTimePicker(
        context: context,
        helpText: title,
        initialTime: current ?? const TimeOfDay(hour: 9, minute: 0),
      );

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<_Draft>(
      valueListenable: _draft,
      builder: (context, draft, _) {
        final error = _error(draft);
        final period = error == null ? _periodOf(draft) : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.l10n.bookingPeriod,
              style: context.textTheme.titleSmall?.bold().colour(
                context.colors.onSurface,
              ),
            ),
            AppSpacing.sm.h,
            Row(
              children: [
                Expanded(
                  child: _PickerField(
                    label: context.l10n.startDate,
                    value: draft.startDate?.ddMMMMyyyy,
                    placeholder: context.l10n.selectDateLabel,
                    icon: Icons.calendar_today_rounded,
                    onTap: () async {
                      final date = await _pickDate(draft.startDate);
                      if (date == null || !mounted) return;
                      final current = _draft.value;
                      // An end before the new start moves with it.
                      final end = current.endDate;
                      _update((
                        startDate: date,
                        startTime: current.startTime,
                        endDate: end == null || end.isBefore(date) ? date : end,
                        endTime: current.endTime,
                      ));
                    },
                  ),
                ),
                AppSpacing.md.w,
                Expanded(
                  child: _PickerField(
                    label: context.l10n.dailyStartTime,
                    value: _at(
                      draft.startDate ?? DateTime(2000),
                      draft.startTime,
                    )?.time12h,
                    placeholder: context.l10n.selectTimeLabel,
                    icon: Icons.schedule_rounded,
                    onTap: () async {
                      final time = await _pickTime(
                        context.l10n.dailyStartTime,
                        draft.startTime,
                      );
                      if (time == null || !mounted) return;
                      final current = _draft.value;
                      _update((
                        startDate: current.startDate,
                        startTime: time,
                        endDate: current.endDate,
                        endTime: current.endTime,
                      ));
                    },
                  ),
                ),
              ],
            ),
            AppSpacing.md.h,
            Row(
              children: [
                Expanded(
                  child: _PickerField(
                    label: context.l10n.endDate,
                    value: draft.endDate?.ddMMMMyyyy,
                    placeholder: context.l10n.selectDateLabel,
                    icon: Icons.event_rounded,
                    onTap: () async {
                      final date = await _pickDate(
                        draft.endDate,
                        from: draft.startDate,
                      );
                      if (date == null || !mounted) return;
                      final current = _draft.value;
                      _update((
                        startDate: current.startDate,
                        startTime: current.startTime,
                        endDate: date,
                        endTime: current.endTime,
                      ));
                    },
                  ),
                ),
                AppSpacing.md.w,
                Expanded(
                  child: _PickerField(
                    label: context.l10n.dailyEndTime,
                    value: _at(
                      draft.endDate ?? DateTime(2000),
                      draft.endTime,
                    )?.time12h,
                    placeholder: context.l10n.selectTimeLabel,
                    icon: Icons.schedule_rounded,
                    onTap: () async {
                      final time = await _pickTime(
                        context.l10n.dailyEndTime,
                        draft.endTime,
                      );
                      if (time == null || !mounted) return;
                      final current = _draft.value;
                      _update((
                        startDate: current.startDate,
                        startTime: current.startTime,
                        endDate: current.endDate,
                        endTime: time,
                      ));
                    },
                  ),
                ),
              ],
            ),
            if (period != null) ...[
              AppSpacing.sm.h,
              Text(
                [
                  context.l10n.periodSummary(
                    period.dayCount,
                    period.dailyHours,
                    period.totalHours,
                  ),
                  if (period.endHour <= period.startHour && period.endHour != 0)
                    context.l10n.endsNextDay,
                ].join(' '),
                style: context.textTheme.bodySmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
            ],
            if (error != null) ...[
              AppSpacing.sm.h,
              Text(
                error,
                style: context.textTheme.bodySmall?.colour(
                  context.colors.error,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String? value;
  final String placeholder;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      onTap: onTap,
      p: AppSpacing.md,
      radius: AppRadius.lg,
      color: context.colors.onPrimary,
      borderColor: context.colors.outlineVariant,
      borderWidth: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: context.textTheme.labelSmall?.colour(
              context.colors.onSurfaceVariant,
            ),
          ),
          AppSpacing.xs.h,
          Row(
            children: [
              Icon(icon, size: AppSizes.iconSm, color: context.colors.primary),
              AppSpacing.xs.w,
              Expanded(
                child: Text(
                  value ?? placeholder,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodyMedium?.semiBold().colour(
                    value == null
                        ? context.colors.onSurfaceVariant
                        : context.colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
