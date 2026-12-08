import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/features/auth/auth.dart';
import 'package:guardup/features/payments/data/enums/transaction_type.enum.dart';
import 'package:guardup/features/payments/data/models/transaction.model.dart';
import 'package:guardup/features/payments/presentation/screens/payment_success.screen.dart';
import 'package:guardup/gen/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class MockAuthBloc extends MockBloc<AuthEvent, AuthState> implements AuthBloc {}

class FakeAuthState extends Fake implements AuthState {
  @override
  bool get isGuard => false;

  @override
  Null get user => null;
}

/// The success screen never settles, so pump past the page transition.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void main() {
  testWidgets('shows the ad receipt and Next returns to the caller', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = MockAuthBloc();
    when(() => auth.state).thenReturn(FakeAuthState());

    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const Text('form')),
        GoRoute(
          path: PaymentSuccessScreen.route,
          builder: (_, state) =>
              PaymentSuccessScreen.fromArgs(state.extra as PaymentSuccessArgs?),
        ),
      ],
    );

    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: auth,
        child: MaterialApp.router(
          theme: AppTheme.darkTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );

    var returned = false;
    unawaited(
      router
          .push(
            PaymentSuccessScreen.route,
            extra: PaymentSuccessArgs(
              subtitle: 'Your ad is published',
              popOnNext: true,
              transaction: TransactionModel(
                id: '1',
                amount: 49,
                type: TransactionType.debit,
                title: 'Ad',
                dateTime: DateTime(2026),
                referenceId: '#AD-1A2B3C4D',
                scheduleText: '30 September 2026 – 30 October 2026',
                discountNote: '',
              ),
            ),
          )
          .then((_) => returned = true),
    );
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.text('Your ad is published'), findsOneWidget);
    expect(find.text('Your Booking has been confirmed.'), findsNothing);

    await tester.ensureVisible(find.text('Next'));
    await tester.tap(find.text('Next'));
    await settle(tester);

    expect(returned, isTrue);
    expect(find.text('form'), findsOneWidget);
  });
}
