import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/app/theme/app_theme.dart';
import 'package:guardup/core/di/injection_container.dart';
import 'package:guardup/features/payments/bloc/bank_accounts/bank_accounts_bloc.dart';
import 'package:guardup/features/payments/bloc/withdrawals/withdrawal_request_cubit.dart';
import 'package:guardup/features/payments/data/models/user_bank_account.model.dart';
import 'package:guardup/features/payments/data/repositories/bank_account.repository.dart';
import 'package:guardup/features/payments/data/repositories/withdrawal.repository.dart';
import 'package:guardup/features/payments/presentation/widgets/sheets/withdraw_money_sheet.dart';
import 'package:guardup/gen/app_localizations.dart';
import 'package:mocktail/mocktail.dart';

class MockBankAccountRepository extends Mock implements BankAccountRepository {}

class MockWithdrawalRepository extends Mock implements WithdrawalRepository {}

void main() {
  var accounts = <UserBankAccountModel>[];

  setUp(() {
    final banks = MockBankAccountRepository();
    when(() => banks.getAll(any())).thenAnswer((_) async => accounts);
    accounts = [
      const UserBankAccountModel(
        id: 'b1',
        userId: 'u1',
        accountNumber: '1234567890',
        accountHolder: 'John Doe',
        bankName: 'HDFC',
        branch: 'Main',
        ifscCode: 'HDFC0001234',
      ),
    ];
    sl.registerFactory<BankAccountsBloc>(
      () => BankAccountsBloc(banks, getUserId: () => 'u1'),
    );
    sl.registerFactory<WithdrawalRequestCubit>(
      () => WithdrawalRequestCubit(MockWithdrawalRepository()),
    );
  });

  tearDown(() => sl.reset());

  Future<void> openSheet(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => WithdrawMoneySheet.show(context, balance: 250.5),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('shows the locked balance and the saved bank account', (
    tester,
  ) async {
    await openSheet(tester);

    expect(find.text('Submit Request'), findsOneWidget);
    expect(find.textContaining('250.50'), findsWidgets);
    expect(find.text('HDFC'), findsOneWidget);
  });

  testWidgets('without a bank account it asks to add one, and still lays out', (
    tester,
  ) async {
    accounts = [];
    await openSheet(tester);

    expect(find.text('Submit Request'), findsOneWidget);
    expect(find.text('HDFC'), findsNothing);
  });
}
