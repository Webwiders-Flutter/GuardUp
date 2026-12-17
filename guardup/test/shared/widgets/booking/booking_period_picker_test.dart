import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/features/booking/data/models/booking_period.model.dart';
import 'package:guardup/features/booking/presentation/widgets/billing_breakdown_sheet.widget.dart';
import 'package:guardup/features/booking/presentation/widgets/guard_busy_popup.dart';
import 'package:guardup/gen/app_localizations.dart';
import 'package:guardup/shared/widgets/booking/booking_period_picker.widget.dart';

/// A fixed number of frames: `pumpAndSettle` never returns while something in
/// a sheet keeps scheduling them.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  Future<void> pump(WidgetTester tester, Widget child) {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  testWidgets('sets the booking once all four values are picked', (
    tester,
  ) async {
    final period = ValueNotifier<BookingPeriod?>(null);
    addTearDown(period.dispose);
    await pump(tester, BookingPeriodPicker(periodNotifier: period));

    // Tomorrow to the day after, so both times are in the future.
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day + 1);
    final end = DateTime(now.year, now.month, now.day + 2);
    Future<void> pickDate(String label, DateTime date) async {
      await tester.tap(find.text(label));
      await settle(tester);
      if (date.month != now.month) {
        await tester.tap(find.byTooltip('Next month'));
        await settle(tester);
      }
      await tester.tap(find.text('${date.day}').last);
      await tester.tap(find.text('OK'));
      await settle(tester);
    }

    Future<void> pickHour(String label, {required bool pm}) async {
      await tester.tap(find.text(label));
      await settle(tester);
      await tester.tap(find.text(pm ? 'PM' : 'AM'));
      await settle(tester);
      await tester.tap(find.text('OK'));
      await settle(tester);
    }

    await pickDate('START DATE', start);
    await pickDate('END DATE', end);
    await pickHour('DAILY START', pm: false);
    expect(period.value, isNull);
    await pickHour('DAILY END', pm: true);

    expect(period.value, isNotNull);
    expect(period.value!.startDate, start);
    expect(period.value!.endDate, end);
    expect(period.value!.dailyHours, 12);
    expect(find.text('2 days × 12 hrs = 24 hrs'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the info button shows the calculation', (tester) async {
    await pump(
      tester,
      BillingInfoButton(
        period: BookingPeriod(
          startDate: DateTime(2026, 12, 14),
          endDate: DateTime(2026, 12, 20),
          startHour: 9,
          endHour: 17,
        ),
        entries: const [(name: 'Guard', rate: 20)],
      ),
    );

    await tester.tap(find.byType(InkResponse));
    await settle(tester);

    expect(find.text('56 hrs × \$20.00'), findsOneWidget);
    expect(find.text('\$1,120.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the popup lists the days that cannot be booked', (tester) async {
    final shift = BookingPeriod(
      startDate: DateTime(2026, 12, 15),
      endDate: DateTime(2026, 12, 15),
      startHour: 9,
      endHour: 17,
    ).shifts.single;

    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showGuardBusyPopup(
            context,
            period: BookingPeriod(
              startDate: DateTime(2026, 12, 15),
              endDate: DateTime(2026, 12, 15),
              startHour: 9,
              endHour: 17,
            ),
            problems: {
              'Guard': [
                (shift: shift, booked: null, isDayOff: true, gaps: const []),
              ],
            },
          ),
          child: const Text('open'),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await settle(tester);

    expect(find.text('1 of 1 day cannot be booked'), findsOneWidget);
    expect(find.text('Tue, Dec 15'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
