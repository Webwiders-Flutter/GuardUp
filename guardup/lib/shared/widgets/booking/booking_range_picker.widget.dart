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
import '/features/booking/data/models/booking_range.model.dart';

typedef _Draft = ({
  DateTime? startDate,
  TimeOfDay? startTime,
  DateTime? endDate,
  TimeOfDay? endTime,
});

/// A date range plus a start and an end time. [rangeNotifier] holds the
/// booking only while all four make a valid one, otherwise `null`.
class BookingRangePicker extends StatefulWidget {
  const BookingRangePicker({
    super.key,
    required this.rangeNotifier,
    this.minimumHours = 1,
    this.maxDays = 90,
  });

  final ValueNotifier<BookingRange?> rangeNotifier;

  /// Fewest hours a booking can last.
  final int minimumHours;

  /// Most days a booking can cover (`admin_settings.max_booking_days`).
  final int maxDays;

  @override
  State<BookingRangePicker> createState() => _BookingRangePickerState();
}

class _BookingRangePickerState extends State<BookingRangePicker> {
  late final ValueNotifier<_Draft> _draft;

  @override
  void initState() {
    super.initState();
    final range = widget.rangeNotifier.value;
    TimeOfDay? timeOf(DateTime? at) =>
        at == null ? null : TimeOfDay(hour: at.hour, minute: at.minute);
    _draft = ValueNotifier((
      startDate: range?.start,
      startTime: timeOf(range?.start),
      endDate: range?.end,
      endTime: timeOf(range?.end),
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

  static BookingRange? _rangeOf(_Draft draft) {
    final start = _at(draft.startDate, draft.startTime);
    var end = _at(draft.endDate, draft.endTime);
    if (start == null || end == null) return null;
    // An end that is not after the start rolls over to the next day
    // (3:30 AM to 2:30 AM means until 2:30 AM the day after).
    if (!end.isAfter(start)) {
      end = DateTime(end.year, end.month, end.day + 1, end.hour, end.minute);
    }
    return BookingRange(start: start, end: end);
  }

  String? _error(_Draft draft) {
    final range = _rangeOf(draft);
    final start = _at(draft.startDate, draft.startTime);
    if (start != null && !start.isAfter(DateTime.now())) {
      return context.l10n.periodStartInPast;
    }
    if (range == null) return null;
    if (!range.end.isAfter(range.start)) {
      return context.l10n.rangeEndBeforeStart;
    }
    if (range.duration < Duration(hours: widget.minimumHours)) {
      return context.l10n.rangeBelowMinimum(widget.minimumHours);
    }
    if (range.dayCount > widget.maxDays) {
      return context.l10n.periodTooLong(widget.maxDays);
    }
    return null;
  }

  void _update(_Draft draft) {
    _draft.value = draft;
    widget.rangeNotifier.value = _error(draft) == null ? _rangeOf(draft) : null;
  }

  Future<void> _pickDates(_Draft draft) async {
    final today = DateTime.now().startOfDay;
    final start = draft.startDate;
    final end = draft.endDate;
    final picked = await showDateRangePicker(
      context: context,
      // The typed entry dialog has no room on short screens.
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365 * 2)),
      initialDateRange: start == null || end == null || start.isBefore(today)
          ? null
          : DateTimeRange(start: start, end: end),
    );
    if (picked == null || !mounted) return;
    final current = _draft.value;
    _update((
      startDate: picked.start,
      startTime: current.startTime,
      endDate: picked.end,
      endTime: current.endTime,
    ));
  }

  Future<void> _pickTime(bool isStart) async {
    final current = _draft.value;
    final time = await showTimePicker(
      context: context,
      helpText: isStart ? context.l10n.startTime : context.l10n.endTime,
      initialTime:
          (isStart ? current.startTime : current.endTime) ??
          const TimeOfDay(hour: 9, minute: 0),
    );
    if (time == null || !mounted) return;
    final latest = _draft.value;
    _update((
      startDate: latest.startDate,
      startTime: isStart ? time : latest.startTime,
      endDate: latest.endDate,
      endTime: isStart ? latest.endTime : time,
    ));
  }

  String? _datesLabel(_Draft draft) {
    final start = draft.startDate;
    // The end date as booked: a rolled over end shows the next day.
    final end = _rangeOf(draft)?.end ?? draft.endDate;
    if (start == null || end == null) return null;
    return DateUtils.isSameDay(start, end)
        ? start.ddMMMMyyyy
        : '${start.ddMMMMyyyy} - ${end.ddMMMMyyyy}';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<_Draft>(
      valueListenable: _draft,
      builder: (context, draft, _) {
        final error = _error(draft);
        final range = error == null ? _rangeOf(draft) : null;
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
            _PickerField(
              label: context.l10n.bookingDates,
              value: _datesLabel(draft),
              placeholder: context.l10n.selectDateLabel,
              icon: Icons.date_range_rounded,
              onTap: () => _pickDates(draft),
            ),
            AppSpacing.md.h,
            Row(
              children: [
                Expanded(
                  child: _PickerField(
                    label: context.l10n.startTime,
                    value: _at(
                      draft.startDate ?? DateTime(2000),
                      draft.startTime,
                    )?.time12h,
                    placeholder: context.l10n.selectTimeLabel,
                    icon: Icons.schedule_rounded,
                    onTap: () => _pickTime(true),
                  ),
                ),
                AppSpacing.md.w,
                Expanded(
                  child: _PickerField(
                    label: context.l10n.endTime,
                    value: _at(
                      draft.endDate ?? DateTime(2000),
                      draft.endTime,
                    )?.time12h,
                    placeholder: context.l10n.selectTimeLabel,
                    icon: Icons.schedule_rounded,
                    onTap: () => _pickTime(false),
                  ),
                ),
              ],
            ),
            if (range != null) ...[
              AppSpacing.sm.h,
              Text(
                context.l10n.rangeElapsed(range.duration.inHours),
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
