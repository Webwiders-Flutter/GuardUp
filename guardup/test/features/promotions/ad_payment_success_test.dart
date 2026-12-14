import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/features/payments/data/enums/transaction_reference_type.enum.dart';
import 'package:guardup/features/payments/data/enums/transaction_type.enum.dart';
import 'package:guardup/features/payments/data/models/transaction.model.dart';
import 'package:guardup/features/payments/presentation/screens/payment_success.screen.dart';
import 'package:guardup/gen/app_localizations.dart';

/// The success screen never settles, so pump past the page transition.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  testWidgets(
    'shows the ad receipt, ignores back and OK returns to the caller',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const Text('form')),
          GoRoute(
            path: PaymentSuccessScreen.route,
            builder: (_, state) =>
                PaymentSuccessScreen(args: state.extra! as PaymentSuccessArgs),
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp.router(
          theme: AppTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      );

      var returned = false;
      unawaited(
        router
            .push(
              PaymentSuccessScreen.route,
              extra: PaymentSuccessArgs(
                transaction: TransactionModel(
                  id: '1a2b3c4d-0000',
                  amount: 49,
                  type: TransactionType.debit,
                  title: 'Ad',
                  dateTime: DateTime(2026, 9, 30),
                  referenceId: '1a2b3c4d-0000',
                  referenceType: TransactionReferenceType.promotion,
                ),
              ),
            )
            .then((_) => returned = true),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(
        find.textContaining('has been published successfully'),
        findsOneWidget,
      );
      expect(find.text('#AD-1A2B3C4D'), findsOneWidget);
      expect(find.text('Sep 30, 2026'), findsOneWidget);
      expect(find.text('Stripe Verified'), findsOneWidget);
      expect(find.text('TOTAL PAID'), findsOneWidget);
      expect(find.text('Includes all taxes & insurance'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(returned, isFalse);

      await tester.ensureVisible(find.text('OK'));
      await tester.tap(find.text('OK'));
      await settle(tester);

      expect(returned, isTrue);
      expect(find.text('form'), findsOneWidget);
    },
  );
}
