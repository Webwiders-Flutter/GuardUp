import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/gen/app_localizations.dart';
import 'package:guardup/shared/widgets/feedbacks/widgets/app_popup.dart';

/// The reason popup behind "Cancel request", "Reject" and "Reject location".
void main() {
  late List<PopupResult<String>?> results;

  Future<void> open(WidgetTester tester) async {
    results = [];
    // A phone with the keyboard open: closing it rebuilds the popup while it
    // is still animating out.
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: TextButton(
              onPressed: () async => results.add(
                await AppPopup.showReasonInput(
                  context: context,
                  title: 'Cancel Booking',
                  message: 'Please share a reason.',
                  hintText: 'Reason',
                  confirmText: 'Cancel request',
                  validationMessage: 'Please enter a reason.',
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// The popup closes: the keyboard goes down during the exit animation.
  Future<void> closing(WidgetTester tester) async {
    await tester.pump();
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(TextFormField), findsNothing);
  }

  testWidgets('a reason is required, then returned', (tester) async {
    await open(tester);
    await tester.tap(find.text('Cancel request'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a reason.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '  Plans changed  ');
    await tester.tap(find.text('Cancel request'));
    await closing(tester);
    expect(results.single?.action, PopupAction.confirm);
    expect(results.single?.data, 'Plans changed');
  });

  testWidgets('Cancel closes the popup without a reason', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextFormField), 'abc');
    await tester.tap(find.text('Cancel'));
    await closing(tester);
    expect(results.single?.action, PopupAction.cancel);
    expect(results.single?.data, isNull);
  });

  testWidgets('tapping outside closes the popup', (tester) async {
    await open(tester);
    await tester.tapAt(const Offset(5, 5));
    await closing(tester);
    expect(results, [null]);
  });
}
