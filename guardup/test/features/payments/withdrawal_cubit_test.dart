import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/payments/bloc/withdrawals/withdrawal_request_cubit.dart';
import 'package:guardup/features/payments/data/enums/withdrawal_status.enum.dart';
import 'package:guardup/features/payments/data/models/withdrawal_request.model.dart';
import 'package:guardup/features/payments/data/repositories/withdrawal.repository.dart';
import 'package:mocktail/mocktail.dart';

class MockWithdrawalRepository extends Mock implements WithdrawalRepository {}

const _pendingMessage =
    'You already have a pending withdrawal request. Please wait until your '
    'existing request is processed before submitting another withdrawal '
    'request.';

void main() {
  late MockWithdrawalRepository repository;

  setUp(() => repository = MockWithdrawalRepository());

  group('WithdrawalRequestCubit', () {
    test('hasPending reports a waiting request', () async {
      when(() => repository.hasPending()).thenAnswer((_) async => true);
      expect(await WithdrawalRequestCubit(repository).hasPending(), isTrue);
    });

    test(
      'a failed pending check does not block: the server checks again',
      () async {
        when(() => repository.hasPending()).thenThrow(ApiException('offline'));
        expect(await WithdrawalRequestCubit(repository).hasPending(), isFalse);
      },
    );

    blocTest<WithdrawalRequestCubit, ApiState<String>>(
      'submits the chosen bank account and succeeds with the request id',
      build: () {
        when(() => repository.request('bank-1')).thenAnswer((_) async => 'w1');
        return WithdrawalRequestCubit(repository);
      },
      act: (cubit) => cubit.submit('bank-1'),
      expect: () => [
        const ApiState<String>.loading(),
        isA<ApiSuccess<String>>(),
      ],
      verify: (_) => verify(() => repository.request('bank-1')).called(1),
    );

    blocTest<WithdrawalRequestCubit, ApiState<String>>(
      'fails with the server message when a request is already pending',
      build: () {
        when(() => repository.request(any()))
            .thenThrow(ApiException(_pendingMessage));
        return WithdrawalRequestCubit(repository);
      },
      act: (cubit) => cubit.submit('bank-1'),
      expect: () => [
        const ApiState<String>.loading(),
        isA<ApiFailure<String>>().having(
          (state) => state.message,
          'message',
          _pendingMessage,
        ),
      ],
    );

    blocTest<WithdrawalRequestCubit, ApiState<String>>(
      'ignores a second tap while the first request is running',
      build: () {
        when(() => repository.request(any())).thenAnswer((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          return 'w1';
        });
        return WithdrawalRequestCubit(repository);
      },
      act: (cubit) async {
        final first = cubit.submit('bank-1');
        await cubit.submit('bank-1');
        await first;
      },
      verify: (_) => verify(() => repository.request(any())).called(1),
    );
  });

  group('WithdrawalRequestModel', () {
    Map<String, dynamic> json(String status) => {
      'id': 'w1',
      'request_number': 'WD000001',
      'amount': 120.5,
      'created_at': '2026-12-22T10:00:00Z',
      'status': status,
      'rejection_reason': 'Wrong IFSC',
      'account_holder': 'John Doe',
      'bank_name': 'HDFC',
      'account_number': '1234567890',
    };

    test('reads the request, status and rejection reason', () {
      final model = WithdrawalRequestModel.fromJson(json('rejected'));
      expect(model.status, WithdrawalStatus.rejected);
      expect(model.rejectionReason, 'Wrong IFSC');
      expect(model.amount, 120.5);
      expect(model.requestNumber, 'WD000001');
    });

    test('an unknown status is treated as pending, never as paid', () {
      final model = WithdrawalRequestModel.fromJson(json('something_new'));
      expect(model.status, WithdrawalStatus.pending);
    });
  });
}
