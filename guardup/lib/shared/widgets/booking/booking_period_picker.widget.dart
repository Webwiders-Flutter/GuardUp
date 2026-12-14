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
import '/shared/widgets/feedbacks/widgets/app_sheet.dart';

typedef _Draft = ({
  DateTime? startDate,
  int? startHour,
  DateTime? endDate,
  int? endHour,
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
      startHour: period?.startHour,
      endDate: period?.endDate,
      endHour: period?.endHour,
    ));
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  static DateTime? _at(DateTime? date, int? hour) =>
      date == null || hour == null
      ? null
      : DateTime(date.year, date.month, date.day, hour);

  static BookingPeriod? _periodOf(_Draft draft) {
    final (:startDate, :startHour, :endDate, :endHour) = draft;
    if (startDate == null ||
        startHour == null ||
        endDate == null ||
        endHour == null) {
      return null;
    }
    return BookingPeriod(
      startDate: startDate,
      endDate: endDate,
      startHour: startHour,
      endHour: endHour,
    );
  }

  String? _error(_Draft draft) {
    final start = _at(draft.startDate, draft.startHour);
    if (start != null && !start.isAfter(DateTime.now())) {
      return context.l10n.periodStartInPast;
    }
    final startHour = draft.startHour;
    final endHour = draft.endHour;
    if (startHour != null && endHour != null) {
      final hours = BookingPeriod.hoursBetween(startHour, endHour);
      if (hours == 0) return context.l10n.dailyTimesEqual;
      if (hours < widget.minimumHours) {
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

  Future<int?> _pickHour(String title, int? current) => AppSheet.show<int>(
    context: context,
    title: title,
    action: AppSheetHeaderAction.close,
    child: Builder(
      builder: (sheetContext) => Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        alignment: WrapAlignment.center,
        children: [
          for (var hour = 0; hour < 24; hour++)
            QuickContainer(
              onTap: () => Navigator.of(sheetContext).pop(hour),
              px: AppSpacing.md,
              py: AppSpacing.sm,
              radius: AppRadius.md,
              color: hour == current
                  ? sheetContext.colors.primary
                  : sheetContext.colors.surfaceContainer,
              child: Text(
                DateTime(2000, 1, 1, hour).time12h,
                style: sheetContext.textTheme.labelLarge?.colour(
                  hour == current
                      ? sheetContext.colors.onPrimary
                      : sheetContext.colors.onSurface,
                ),
              ),
            ),
        ],
      ),
    ),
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
                        startHour: current.startHour,
                        endDate: end == null || end.isBefore(date) ? date : end,
                        endHour: current.endHour,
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
                      draft.startHour,
                    )?.time12h,
                    placeholder: context.l10n.selectTimeLabel,
                    icon: Icons.schedule_rounded,
                    onTap: () async {
                      final hour = await _pickHour(
                        context.l10n.dailyStartTime,
                        draft.startHour,
                      );
                      if (hour == null || !mounted) return;
                      final current = _draft.value;
                      _update((
                        startDate: current.startDate,
                        startHour: hour,
                        endDate: current.endDate,
                        endHour: current.endHour,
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
                        startHour: current.startHour,
                        endDate: date,
                        endHour: current.endHour,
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
                      draft.endHour,
                    )?.time12h,
                    placeholder: context.l10n.selectTimeLabel,
                    icon: Icons.schedule_rounded,
                    onTap: () async {
                      final hour = await _pickHour(
                        context.l10n.dailyEndTime,
                        draft.endHour,
                      );
                      if (hour == null || !mounted) return;
                      final current = _draft.value;
                      _update((
                        startDate: current.startDate,
                        startHour: current.startHour,
                        endDate: current.endDate,
                        endHour: hour,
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
