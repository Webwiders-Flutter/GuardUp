import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/utils/availability_intersection.dart';
import '/features/body_guard/data/enums/week_day.enum.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '/features/body_guard/data/models/user_availability.model.dart';
import '/features/booking/data/models/booking_slot.model.dart';
import '/features/settings/bloc/admin_settings_cubit.dart';
import 'booking_slot_draft.dart';

/// Shared multi-date, multi-slot booking schedule builder UI.
///
/// Computes intersecting open shift windows from [bodyguards] availability,
/// existing [bookedSlots], and current draft slots, while enforcing
/// [AdminSettingsCubit]'s `minimumBookingHours`.
///
/// When [openSchedule] is `true`, uses the full `00:00–24:00` day window and
/// skips guard availability intersection and booked-slot subtraction (used when
/// picking slots before selecting guards).
class BookingSlotSelector extends StatefulWidget {
  final List<BodyGuardModel> bodyguards;
  final List<BookingSlotModel> bookedSlots;
  final ValueNotifier<List<BookingSlotDraft>>? slotsNotifier;
  final ValueChanged<DateTime>? onDateChanged;
  final DateTime? initialDate;
  final int dateCount;
  final bool openSchedule;

  const BookingSlotSelector({
    super.key,
    this.bodyguards = const [],
    this.bookedSlots = const [],
    this.slotsNotifier,
    this.onDateChanged,
    this.initialDate,
    this.dateCount = 14,
    this.openSchedule = false,
  });

  @override
  State<BookingSlotSelector> createState() => _BookingSlotSelectorState();
}

class _BookingSlotSelectorState extends State<BookingSlotSelector> {
  static const AvailabilityHourRange _defaultShiftRange = AvailabilityHourRange(
    startHour: 10,
    endHour: 19,
  );

  late final DateTime _baseDate;
  late final ValueNotifier<List<DateTime>> _datesNotifier;
  late final ValueNotifier<DateTime> _selectedDateNotifier;
  late final ValueNotifier<TimeOfDay> _selectedStartTimeNotifier;
  late final ValueNotifier<int> _durationHoursNotifier;
  late final ValueNotifier<List<BookingSlotDraft>> _slotsNotifier;
  late final bool _ownsSlotsNotifier;
  final ScrollController _dateScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final seed = widget.initialDate ?? DateTime.now();
    _baseDate = DateTime(seed.year, seed.month, seed.day);
    _datesNotifier = ValueNotifier<List<DateTime>>(
      List.generate(
        widget.dateCount,
        (index) => _baseDate.add(Duration(days: index)),
      ),
    );
    _selectedDateNotifier = ValueNotifier<DateTime>(_baseDate);
    _selectedStartTimeNotifier = ValueNotifier<TimeOfDay>(
      const TimeOfDay(hour: 10, minute: 0),
    );
    _durationHoursNotifier = ValueNotifier<int>(1);

    _ownsSlotsNotifier = widget.slotsNotifier == null;
    _slotsNotifier =
        widget.slotsNotifier ?? ValueNotifier<List<BookingSlotDraft>>([]);
  }

  @override
  void dispose() {
    _dateScrollController.dispose();
    _datesNotifier.dispose();
    _selectedDateNotifier.dispose();
    _selectedStartTimeNotifier.dispose();
    _durationHoursNotifier.dispose();
    if (_ownsSlotsNotifier) {
      _slotsNotifier.dispose();
    }
    super.dispose();
  }

  double get _totalHourlyRate =>
      widget.bodyguards.fold<double>(0.0, (sum, g) => sum + g.hourlyRate);

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static const AvailabilityHourRange _openDayRange = AvailabilityHourRange(
    startHour: 0,
    endHour: 24,
  );

  /// Trims [windows] on today so slots whose start hour has already passed
  /// (current hour or earlier) are not offered.
  List<AvailabilityHourRange> _filterFutureWindows(
    DateTime date,
    List<AvailabilityHourRange> windows,
  ) {
    final now = DateTime.now();
    if (!_isSameDay(date, now)) return windows;
    final minStartHour = now.hour + 1;
    return [
      for (final w in windows)
        if (w.endHour > minStartHour)
          AvailabilityHourRange(
            startHour: w.startHour > minStartHour ? w.startHour : minStartHour,
            endHour: w.endHour,
          ),
    ];
  }

  /// Computes remaining open windows for [date] across [widget.bodyguards]
  /// after subtracting [widget.bookedSlots] and [draftSlots].
  List<AvailabilityHourRange> _openWindowsForDate(
    DateTime date,
    AvailabilityHourRange fallbackShiftRange,
    List<BookingSlotDraft> draftSlots,
  ) {
    if (widget.openSchedule) {
      return _filterFutureWindows(
        date,
        AvailabilityIntersectionUtil.openHourWindows(
          availabilities: const [],
          date: date,
          bookedSlots: const [],
          draftSlots: draftSlots,
          fallbackRange: _openDayRange,
        ),
      );
    }

    final guardsWithAvailability = widget.bodyguards
        .where((g) => g.availabilities != null && g.availabilities!.isNotEmpty)
        .toList();
    if (guardsWithAvailability.isEmpty) {
      return _filterFutureWindows(
        date,
        AvailabilityIntersectionUtil.openHourWindows(
          availabilities: const [],
          date: date,
          bookedSlots: widget.bookedSlots,
          draftSlots: draftSlots,
          fallbackRange: fallbackShiftRange,
        ),
      );
    }

    final weekDay = WeekDay.fromDateTime(date);
    final daySlots = <UserAvailabilityModel>[];
    for (final guard in guardsWithAvailability) {
      final matches = guard.availabilities!
          .where((a) => a.dayOfWeek == weekDay)
          .toList();
      if (matches.isEmpty) return const [];
      daySlots.addAll(matches);
    }

    return _filterFutureWindows(
      date,
      AvailabilityIntersectionUtil.openHourWindows(
        availabilities: daySlots,
        date: date,
        bookedSlots: widget.bookedSlots,
        draftSlots: draftSlots,
      ),
    );
  }

  /// Base shift range for [date] (before subtracting booked/draft slots).
  AvailabilityHourRange? _baseShiftRangeForDate(
    DateTime date,
    AvailabilityHourRange fallbackShiftRange,
  ) {
    final windows = _openWindowsForDate(date, fallbackShiftRange, const []);
    if (windows.isEmpty) return null;
    return AvailabilityHourRange(
      startHour: windows.first.startHour,
      endHour: windows.last.endHour,
    );
  }

  Future<void> _pickCustomDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDateNotifier.value.isBefore(_baseDate)
          ? _baseDate
          : _selectedDateNotifier.value,
      firstDate: _baseDate,
      lastDate: _baseDate.add(const Duration(days: 365 * 2)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: context.colors.primary,
              onPrimary: context.colors.onPrimary,
              surface: context.colors.surfaceContainer,
              onSurface: context.colors.onSurface,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;

    final normalized = DateTime(picked.year, picked.month, picked.day);
    final remaining = _datesNotifier.value
        .where((d) => !_isSameDay(d, normalized))
        .toList();
    _datesNotifier.value = [normalized, ...remaining];
    _selectedDateNotifier.value = normalized;
    widget.onDateChanged?.call(normalized);

    if (_dateScrollController.hasClients) {
      _dateScrollController.animateTo(
        0,
        duration: AppDurations.fast,
        curve: Curves.easeOut,
      );
    }
  }

  void _addSlotForSelectedDate(TimeOfDay start, int durationHours) {
    final newSlot = BookingSlotDraft(
      date: _selectedDateNotifier.value,
      startTime: start,
      durationHours: durationHours,
    );
    _slotsNotifier.value = BookingSlotDraft.mergeContiguous([
      ..._slotsNotifier.value,
      newSlot,
    ]);
  }

  void _removeSlot(BookingSlotDraft slot) {
    final updated = List<BookingSlotDraft>.from(_slotsNotifier.value);
    updated.remove(slot);
    _slotsNotifier.value = updated;
  }

  void _decrementDuration(int minBookingHours) {
    final current = _durationHoursNotifier.value;
    if (current > minBookingHours) {
      _durationHoursNotifier.value = current - 1;
    }
  }

  void _incrementDuration(int minBookingHours, int maxBookingHours) {
    final current = _durationHoursNotifier.value < minBookingHours
        ? minBookingHours
        : _durationHoursNotifier.value;
    if (current < maxBookingHours) {
      _durationHoursNotifier.value = current + 1;
    }
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  String _formatCompactTime(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final period = time.period == DayPeriod.am ? 'am' : 'pm';
    return time.minute == 0
        ? '$hour$period'
        : '$hour:${time.minute.toString().padLeft(2, '0')}$period';
  }

  String _formatShiftRange(AvailabilityHourRange? range) {
    if (range == null) return 'Unavailable';
    final start = _formatCompactTime(
      TimeOfDay(hour: range.startHour, minute: 0),
    );
    final end = _formatCompactTime(
      range.endHour >= 24
          ? const TimeOfDay(hour: 23, minute: 59)
          : TimeOfDay(hour: range.endHour, minute: 0),
    );
    return '$start–$end';
  }

  TimeOfDay _computeEndTime(TimeOfDay start, int hours) {
    final totalMinutes = start.hour * 60 + start.minute + hours * 60;
    if (totalMinutes >= 24 * 60) {
      return const TimeOfDay(hour: 23, minute: 59);
    }
    return TimeOfDay(hour: totalMinutes ~/ 60, minute: totalMinutes % 60);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context
        .select<
          AdminSettingsCubit,
          ({int minHours, int startHour, int endHour})
        >(
          (cubit) => (
            minHours: cubit.settings.minimumBookingHours,
            startHour: cubit.settings.defaultStartHour,
            endHour: cubit.settings.defaultEndHour,
          ),
        );
    final minBookingHours = settings.minHours < 1 ? 1 : settings.minHours;
    final defaultShiftRange = settings.endHour > settings.startHour
        ? AvailabilityHourRange(
            startHour: settings.startHour,
            endHour: settings.endHour,
          )
        : _defaultShiftRange;

    return ListenableBuilder(
      listenable: Listenable.merge([
        _datesNotifier,
        _selectedDateNotifier,
        _selectedStartTimeNotifier,
        _durationHoursNotifier,
        _slotsNotifier,
      ]),
      builder: (context, _) {
        final availableDates = _datesNotifier.value;
        final selectedDate = _selectedDateNotifier.value;
        final allSlots = _slotsNotifier.value;
        final daySlots = allSlots
            .where((s) => s.isSameDay(selectedDate))
            .toList();
        final baseShiftRange = _baseShiftRangeForDate(
          selectedDate,
          defaultShiftRange,
        );
        final openWindows = _openWindowsForDate(
          selectedDate,
          defaultShiftRange,
          allSlots,
        );
        final startTimeOptions = [
          for (final window in openWindows)
            for (
              int hour = window.startHour;
              hour + minBookingHours <= window.endHour;
              hour++
            )
              TimeOfDay(hour: hour, minute: 0),
        ];
        final rawStart = _selectedStartTimeNotifier.value;
        final selectedStart =
            startTimeOptions.any(
              (o) => o.hour == rawStart.hour && o.minute == rawStart.minute,
            )
            ? rawStart
            : (startTimeOptions.isNotEmpty ? startTimeOptions.first : rawStart);
        final containingWindow = openWindows
            .cast<AvailabilityHourRange?>()
            .firstWhere(
              (w) =>
                  w != null &&
                  selectedStart.hour >= w.startHour &&
                  selectedStart.hour < w.endHour,
              orElse: () => null,
            );
        final maxBookingHours = containingWindow == null
            ? minBookingHours
            : (containingWindow.endHour - selectedStart.hour).clamp(
                minBookingHours,
                24,
              );
        final durationHours = _durationHoursNotifier.value.clamp(
          minBookingHours,
          maxBookingHours,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildDateSelectorCard(
              context,
              availableDates: availableDates,
              selectedDate: selectedDate,
              allSlots: allSlots,
              defaultShiftRange: defaultShiftRange,
            ),
            AppSpacing.md.h,
            _buildSlotBuilderCard(
              context,
              selectedDate: selectedDate,
              baseShiftRange: baseShiftRange,
              openWindows: openWindows,
              startTimeOptions: startTimeOptions,
              selectedStart: selectedStart,
              durationHours: durationHours,
              minBookingHours: minBookingHours,
              maxBookingHours: maxBookingHours,
              daySlots: daySlots,
            ),
            AppSpacing.md.h,
            _buildAllSelectedSlotsCard(context, allSlots),
          ],
        );
      },
    );
  }

  Widget _buildDateSelectorCard(
    BuildContext context, {
    required List<DateTime> availableDates,
    required DateTime selectedDate,
    required List<BookingSlotDraft> allSlots,
    required AvailabilityHourRange defaultShiftRange,
  }) {
    final selectedDateLabel = selectedDate.shortDayMonth;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _StepHeader(step: 1, title: context.l10n.selectDates),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    selectedDateLabel,
                    style: context.textTheme.labelMedium?.semiBold().colour(
                      context.colors.primary,
                    ),
                  ),
                  AppSpacing.sm.w,
                  QuickContainer(
                    px: AppSpacing.sm,
                    py: AppSpacing.xs,
                    radius: AppRadius.full,
                    color: context.colors.primary.withValues(alpha: 0.12),
                    borderColor: context.colors.primary.withValues(alpha: 0.4),
                    borderWidth: 0.8,
                    onTap: _pickCustomDate,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_month_rounded,
                          size: AppSizes.iconXs,
                          color: context.colors.primary,
                        ),
                        AppSpacing.xxs.w,
                        Text(
                          context.l10n.pickDate,
                          style: context.textTheme.labelSmall
                              ?.semiBold()
                              .colour(context.colors.primary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          AppSpacing.md.h,
          SingleChildScrollView(
            controller: _dateScrollController,
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 0; i < availableDates.length; i++) ...[
                  if (i > 0) AppSpacing.sm.w,
                  _DateOptionTile(
                    date: availableDates[i],
                    isSelected: _isSameDay(availableDates[i], selectedDate),
                    slotCount: allSlots
                        .where((s) => s.isSameDay(availableDates[i]))
                        .length,
                    shiftLabel: _formatShiftRange(
                      _baseShiftRangeForDate(
                        availableDates[i],
                        defaultShiftRange,
                      ),
                    ),
                    onTap: () {
                      _selectedDateNotifier.value = availableDates[i];
                      widget.onDateChanged?.call(availableDates[i]);
                    },
                  ),
                ],
                AppSpacing.sm.w,
                _CustomDateTile(onTap: _pickCustomDate),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlotBuilderCard(
    BuildContext context, {
    required DateTime selectedDate,
    required AvailabilityHourRange? baseShiftRange,
    required List<AvailabilityHourRange> openWindows,
    required List<TimeOfDay> startTimeOptions,
    required TimeOfDay selectedStart,
    required int durationHours,
    required int minBookingHours,
    required int maxBookingHours,
    required List<BookingSlotDraft> daySlots,
  }) {
    final dayShort = selectedDate.shortDayName;
    final dayTotalHours = daySlots.fold<int>(
      0,
      (sum, s) => sum + s.durationHours,
    );
    final shiftLabel = _formatShiftRange(baseShiftRange);
    final previewEnd = _computeEndTime(selectedStart, durationHours);
    final previewRange =
        '${_formatTime(selectedStart)} – ${_formatTime(previewEnd)}';
    final hourlyRate = _totalHourlyRate;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _StepHeader(step: 2, title: context.l10n.buildTimeSlots),
              QuickContainer(
                px: AppSpacing.smd,
                py: AppSpacing.xs,
                radius: AppRadius.full,
                color: context.colors.surfaceContainerHigh,
                borderColor: context.colors.outlineVariant,
                borderWidth: 0.8,
                child: Text(
                  shiftLabel,
                  style: context.textTheme.labelSmall?.medium().colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.md.h,

          // Selected slots for the active day
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.selectedSlotsOnDay(dayShort),
                style: context.textTheme.labelMedium?.semiBold().colour(
                  context.colors.primary,
                ),
              ),
              Text(
                '${context.l10n.slotCount(daySlots.length)} (${context.l10n.hrsCount(dayTotalHours)})',
                style: context.textTheme.labelSmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          AppSpacing.sm.h,

          if (daySlots.isEmpty)
            QuickContainer(
              w: double.infinity,
              p: AppSpacing.md,
              radius: AppRadius.md,
              color: context.colors.surfaceContainer,
              borderColor: context.colors.outlineVariant.withValues(alpha: 0.5),
              borderWidth: 1,
              child: Text(
                context.l10n.noSlotsSelectedYet,
                style: context.textTheme.bodySmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            )
          else
            Column(
              children: [
                for (int i = 0; i < daySlots.length; i++) ...[
                  if (i > 0) AppSpacing.sm.h,
                  _SelectedSlotItemCard(
                    index: i + 1,
                    timeRange:
                        '${_formatTime(daySlots[i].startTime)} – ${_formatTime(daySlots[i].endTime)}',
                    subtitle: widget.openSchedule
                        ? context.l10n.hrsCount(daySlots[i].durationHours)
                        : '${context.l10n.hrsCount(daySlots[i].durationHours)} • ${daySlots[i].cost(hourlyRate).toUsd}',
                    onRemove: () => _removeSlot(daySlots[i]),
                  ),
                ],
              ],
            ),

          if (startTimeOptions.isNotEmpty) ...[
            AppSpacing.md.h,
            Divider(
              color: context.colors.outlineVariant.withValues(alpha: 0.4),
              height: 1,
            ),
            AppSpacing.md.h,

            // Remaining open windows indicator
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                Text(
                  context.l10n.remainingOpenWindows,
                  style: context.textTheme.bodySmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
                for (final window in openWindows)
                  QuickContainer(
                    px: AppSpacing.smd,
                    py: AppSpacing.xs,
                    radius: AppRadius.sm,
                    color: context.colors.primary.withValues(alpha: 0.12),
                    borderColor: context.colors.primary.withValues(alpha: 0.35),
                    borderWidth: 0.8,
                    child: Text(
                      _formatShiftRange(window),
                      style: context.textTheme.labelSmall?.semiBold().colour(
                        context.colors.primary,
                      ),
                    ),
                  ),
              ],
            ),
            AppSpacing.md.h,

            // Start time chip grid
            Text(
              context.l10n.pickStartTimeForNextSlot,
              style: context.textTheme.bodySmall?.medium().colour(
                context.colors.onSurfaceVariant,
              ),
            ),
            AppSpacing.sm.h,
            LayoutBuilder(
              builder: (context, constraints) {
                const columns = 3;
                final itemWidth =
                    (constraints.maxWidth - (AppSpacing.sm * (columns - 1))) /
                    columns;
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: startTimeOptions.map((option) {
                    final isSelected =
                        option.hour == selectedStart.hour &&
                        option.minute == selectedStart.minute;
                    return QuickContainer(
                      w: itemWidth,
                      py: AppSpacing.smd,
                      radius: AppRadius.md,
                      color: isSelected
                          ? context.colors.primary
                          : context.colors.surfaceContainer,
                      borderColor: isSelected
                          ? context.colors.primary
                          : context.colors.outlineVariant,
                      borderWidth: 1,
                      alignment: Alignment.center,
                      onTap: () => _selectedStartTimeNotifier.value = option,
                      child: Text(
                        _formatTime(option),
                        style: context.textTheme.labelMedium?.semiBold().colour(
                          isSelected
                              ? context.colors.onPrimary
                              : context.colors.onSurface,
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            AppSpacing.md.h,
            Divider(
              color: context.colors.outlineVariant.withValues(alpha: 0.4),
              height: 1,
            ),
            AppSpacing.md.h,

            // Hour counter & preview range
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.slotDuration,
                      style: context.textTheme.bodySmall?.colour(
                        context.colors.onSurfaceVariant,
                      ),
                    ),
                    AppSpacing.xxs.h,
                    Text(
                      previewRange,
                      style: context.textTheme.titleSmall?.bold().colour(
                        context.colors.onSurface,
                      ),
                    ),
                  ],
                ),
                _HourStepper(
                  hoursText: context.l10n.hrsCount(durationHours),
                  canDecrement: durationHours > minBookingHours,
                  canIncrement: durationHours < maxBookingHours,
                  onDecrement: () => _decrementDuration(minBookingHours),
                  onIncrement: () =>
                      _incrementDuration(minBookingHours, maxBookingHours),
                ),
              ],
            ),
            AppSpacing.md.h,

            // Add Slot Button
            QuickContainer(
              w: double.infinity,
              py: AppSpacing.md,
              radius: AppRadius.md,
              color: context.colors.primary.withValues(alpha: 0.14),
              borderColor: context.colors.primary,
              borderWidth: 1,
              onTap: () =>
                  _addSlotForSelectedDate(selectedStart, durationHours),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_rounded,
                    size: AppSizes.iconMd,
                    color: context.colors.primary,
                  ),
                  AppSpacing.xs.w,
                  Text(
                    context.l10n.addSlotWithRange(previewRange),
                    style: context.textTheme.labelLarge?.semiBold().colour(
                      context.colors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAllSelectedSlotsCard(
    BuildContext context,
    List<BookingSlotDraft> allSlots,
  ) {
    final totalHours = allSlots.fold<int>(0, (sum, s) => sum + s.durationHours);
    final hourlyRate = _totalHourlyRate;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.allSelectedSlots,
                style: context.textTheme.labelMedium
                    ?.bold()
                    .copyWith(letterSpacing: 0.8)
                    .colour(context.colors.onSurfaceVariant),
              ),
              Text(
                context.l10n.hrsTotalCount(totalHours),
                style: context.textTheme.labelLarge?.bold().colour(
                  context.colors.primary,
                ),
              ),
            ],
          ),
          AppSpacing.sm.h,
          if (allSlots.isEmpty)
            Text(
              context.l10n.noSlotsSelectedYet,
              style: context.textTheme.bodySmall?.colour(
                context.colors.onSurfaceVariant,
              ),
            )
          else
            Column(
              children: [
                for (int i = 0; i < allSlots.length; i++) ...[
                  if (i > 0) AppSpacing.xs.h,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${allSlots[i].date.shortDayMonth} • ${_formatCompactTime(allSlots[i].startTime)}–${_formatCompactTime(allSlots[i].endTime)}',
                          style: context.textTheme.bodySmall?.medium().colour(
                            context.colors.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        widget.openSchedule
                            ? context.l10n.hrsCount(allSlots[i].durationHours)
                            : '${context.l10n.hrsCount(allSlots[i].durationHours)} (${allSlots[i].cost(hourlyRate).toUsd})',
                        style: context.textTheme.bodySmall?.semiBold().colour(
                          context.colors.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final Widget child;

  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.md,
      radius: AppRadius.lg,
      color: context.colors.onPrimary,
      borderColor: context.colors.borderColor.withValues(alpha: 0.5),
      borderWidth: 1,
      child: child,
    );
  }
}

class _StepHeader extends StatelessWidget {
  final int step;
  final String title;

  const _StepHeader({required this.step, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        QuickContainer(
          w: 22,
          h: 22,
          shape: .circle,
          color: context.colors.primary,
          alignment: Alignment.center,
          child: Text(
            '$step',
            style: context.textTheme.labelSmall?.bold().colour(
              context.colors.onPrimary,
            ),
          ),
        ),
        AppSpacing.sm.w,
        Text(
          title,
          style: context.textTheme.titleSmall?.bold().colour(
            context.colors.onSurface,
          ),
        ),
      ],
    );
  }
}

class _DateOptionTile extends StatelessWidget {
  final DateTime date;
  final bool isSelected;
  final int slotCount;
  final String shiftLabel;
  final VoidCallback onTap;

  const _DateOptionTile({
    required this.date,
    required this.isSelected,
    required this.slotCount,
    required this.shiftLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final weekday = date.shortDayName.toUpperCase();
    final dayNumber = '${date.day}';

    return QuickContainer(
      w: 76,
      py: AppSpacing.sm,
      px: AppSpacing.xs,
      radius: AppRadius.lg,
      color: isSelected
          ? context.colors.primary.withValues(alpha: 0.14)
          : context.colors.surfaceContainer,
      borderColor: isSelected
          ? context.colors.primary
          : context.colors.outlineVariant,
      borderWidth: isSelected ? 1.5 : 1,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            weekday,
            style: context.textTheme.labelSmall?.semiBold().colour(
              isSelected
                  ? context.colors.primary
                  : context.colors.onSurfaceVariant,
            ),
          ),
          AppSpacing.xxs.h,
          Text(
            dayNumber,
            style: context.textTheme.titleMedium?.bold().colour(
              context.colors.onSurface,
            ),
          ),
          AppSpacing.xs.h,
          QuickContainer(
            px: AppSpacing.sm,
            py: AppSpacing.xxs,
            radius: AppRadius.sm,
            color: slotCount > 0
                ? context.colors.primary
                : context.colors.surfaceContainerHigh,
            child: Text(
              slotCount > 0 ? context.l10n.slotCount(slotCount) : shiftLabel,
              style: context.textTheme.labelSmall
                  ?.copyWith(fontSize: 10)
                  .semiBold()
                  .colour(
                    slotCount > 0
                        ? context.colors.onPrimary
                        : context.colors.onSurfaceVariant,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomDateTile extends StatelessWidget {
  final VoidCallback onTap;

  const _CustomDateTile({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      w: 76,
      py: AppSpacing.md,
      px: AppSpacing.xs,
      radius: AppRadius.lg,
      color: context.colors.surfaceContainer,
      borderColor: context.colors.primary.withValues(alpha: 0.45),
      borderWidth: 1,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.calendar_month_rounded,
            size: AppSizes.iconMd,
            color: context.colors.primary,
          ),
          AppSpacing.xs.h,
          Text(
            context.l10n.custom,
            style: context.textTheme.labelSmall?.semiBold().colour(
              context.colors.primary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          AppSpacing.xxs.h,
          Text(
            '+',
            style: context.textTheme.labelMedium?.bold().colour(
              context.colors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedSlotItemCard extends StatelessWidget {
  final int index;
  final String timeRange;
  final String subtitle;
  final VoidCallback onRemove;

  const _SelectedSlotItemCard({
    required this.index,
    required this.timeRange,
    required this.subtitle,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.smd,
      radius: AppRadius.md,
      color: context.colors.primary.withValues(alpha: 0.1),
      borderColor: context.colors.primary.withValues(alpha: 0.45),
      borderWidth: 1,
      child: Row(
        children: [
          QuickContainer(
            w: 24,
            h: 24,
            shape: .circle,
            color: context.colors.primary,
            alignment: Alignment.center,
            child: Text(
              '$index',
              style: context.textTheme.labelSmall?.bold().colour(
                context.colors.onPrimary,
              ),
            ),
          ),
          AppSpacing.smd.w,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  timeRange,
                  style: context.textTheme.labelLarge?.bold().colour(
                    context.colors.onSurface,
                  ),
                ),
                AppSpacing.xxs.h,
                Text(
                  subtitle,
                  style: context.textTheme.labelSmall?.semiBold().colour(
                    context.colors.primary,
                  ),
                ),
              ],
            ),
          ),
          QuickContainer(
            px: AppSpacing.smd,
            py: AppSpacing.xs,
            radius: AppRadius.sm,
            color: context.colors.error.withValues(alpha: 0.1),
            borderColor: context.colors.error.withValues(alpha: 0.5),
            borderWidth: 1,
            onTap: onRemove,
            child: Text(
              context.l10n.remove,
              style: context.textTheme.labelSmall?.semiBold().colour(
                context.colors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HourStepper extends StatelessWidget {
  final String hoursText;
  final bool canDecrement;
  final bool canIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _HourStepper({
    required this.hoursText,
    required this.canDecrement,
    required this.canIncrement,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      p: AppSpacing.xs,
      radius: AppRadius.lg,
      color: context.colors.surfaceContainer,
      borderColor: context.colors.outlineVariant,
      borderWidth: 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepperButton(
            icon: Icons.remove_rounded,
            enabled: canDecrement,
            onTap: onDecrement,
          ),
          Padding(
            padding: AppSpacing.md.xPadding,
            child: Text(
              hoursText,
              style: context.textTheme.labelLarge?.bold().colour(
                context.colors.primary,
              ),
            ),
          ),
          _StepperButton(
            icon: Icons.add_rounded,
            enabled: canIncrement,
            onTap: onIncrement,
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  const _StepperButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      w: 32,
      h: 32,
      radius: AppRadius.md,
      color: context.colors.surfaceContainerHigh,
      alignment: Alignment.center,
      onTap: enabled ? onTap : null,
      child: Icon(
        icon,
        size: AppSizes.iconSm,
        color: enabled
            ? context.colors.onSurface
            : context.colors.onSurfaceVariant.withValues(alpha: 0.4),
      ),
    );
  }
}
