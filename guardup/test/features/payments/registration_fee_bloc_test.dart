import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/auth/data/enums/user_role.enum.dart';
import 'package:guardup/features/auth/data/repositories/user.repository.dart';
import 'package:guardup/features/payments/bloc/registration_fee/registration_fee_bloc.dart';
import 'package:guardup/features/payments/data/enums/transaction_reference_type.enum.dart';
import 'package:guardup/features/payments/data/enums/transaction_type.enum.dart';
import 'package:guardup/features/payments/data/models/payment_request.model.dart';
import 'package:guardup/features/payments/data/models/payment_result.model.dart';
import 'package:guardup/features/payments/data/services/payment.service.dart';
import 'package:guardup/features/settings/bloc/admin_settings_cubit.dart';

class _MockAdminSettingsCubit extends Mock implements AdminSettingsCubit {}

class _MockUserRepository extends Mock implements UserRepository {}

class _MockPaymentService extends Mock implements PaymentService {}

void main() {
  late _MockAdminSettingsCubit adminSettingsCubit;
  late _MockUserRepository userRepository;
  late _MockPaymentService paymentService;
  late int callbackCount;

  setUp(() {
    callbackCount = 0;
    adminSettingsCubit = _MockAdminSettingsCubit();
    userRepository = _MockUserRepository();
    paymentService = _MockPaymentService();
    when(
      () => paymentService.pay(const RegistrationPayment()),
    ).thenAnswer((_) async => const PaymentResult.paid(paymentId: 'pi_test_1'));
    when(() => paymentService.gatewayName(const RegistrationPayment()))
        .thenReturn('Test gateway');
  });

  RegistrationFeeBloc buildBloc({
    UserRole role = UserRole.guard,
    String? currentUserId = 'user-1',
    void Function()? onPaymentRecorded,
  }) => RegistrationFeeBloc(
    adminSettingsCubit: adminSettingsCubit,
    userRepository: userRepository,
    paymentService: paymentService,
    role: role,
    getCurrentUserId: () => currentUserId,
    onPaymentRecorded: onPaymentRecorded,
    pollInterval: Duration.zero,
  );

  group('RegistrationFeeBloc', () {
    blocTest<RegistrationFeeBloc, RegistrationFeeState>(
      'Submitted emits failure when no current user is available',
      build: () => buildBloc(currentUserId: null),
      act: (bloc) => bloc.add(const RegistrationFeeSubmitted()),
      expect: () => [
        predicate<RegistrationFeeState>(
          (s) =>
              s.paymentStatus.isFailure &&
              s.paymentStatus.errorMessageOrNull ==
                  'Your session has expired. Please sign in again.',
        ),
      ],
    );

    blocTest<RegistrationFeeBloc, RegistrationFeeState>(
      'after the payment waits for the server and returns the receipt',
      build: () {
        when(() => adminSettingsCubit.getRegistrationFee(UserRole.company))
            .thenReturn(199.0);
        var looks = 0;
        when(() => userRepository.isSubmittedForReview('user-1'))
            .thenAnswer((_) async => ++looks == 3);
        return buildBloc(
          role: UserRole.company,
          onPaymentRecorded: () => callbackCount++,
        );
      },
      act: (bloc) => bloc.add(const RegistrationFeeSubmitted()),
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        final tx = bloc.state.paymentStatus.dataOrNull!;
        expect(tx.id, 'pi_test_1');
        expect(tx.gateway, 'Test gateway');
        expect(tx.amount, 199.0);
        expect(tx.type, TransactionType.debit);
        expect(tx.referenceType, TransactionReferenceType.registration);
        expect(tx.referenceId, 'user-1');
        expect(callbackCount, 1);
        verify(() => userRepository.isSubmittedForReview('user-1')).called(3);
        verifyNever(() => userRepository.submitFreeRegistration());
      },
    );

    blocTest<RegistrationFeeBloc, RegistrationFeeState>(
      'a paid fee is never reported as failed when the server is slow',
      build: () {
        when(() => adminSettingsCubit.getRegistrationFee(UserRole.guard))
            .thenReturn(49.0);
        when(() => userRepository.isSubmittedForReview('user-1'))
            .thenThrow(ApiException('offline'));
        return buildBloc();
      },
      act: (bloc) => bloc.add(const RegistrationFeeSubmitted()),
      wait: const Duration(milliseconds: 50),
      verify: (bloc) => expect(bloc.state.paymentStatus.isSuccess, isTrue),
    );

    blocTest<RegistrationFeeBloc, RegistrationFeeState>(
      'a closed checkout goes back to the start',
      build: () {
        when(() => adminSettingsCubit.getRegistrationFee(UserRole.guard))
            .thenReturn(49.0);
        when(() => paymentService.pay(const RegistrationPayment()))
            .thenAnswer((_) async => const PaymentResult.cancelled());
        return buildBloc();
      },
      act: (bloc) => bloc.add(const RegistrationFeeSubmitted()),
      expect: () => const [
        RegistrationFeeState(paymentStatus: ApiState.loading()),
        RegistrationFeeState(),
      ],
      verify: (_) => verifyZeroInteractions(userRepository),
    );

    blocTest<RegistrationFeeBloc, RegistrationFeeState>(
      'without a fee submits the account and takes no payment',
      build: () {
        when(() => adminSettingsCubit.getRegistrationFee(UserRole.guard))
            .thenReturn(0);
        when(() => userRepository.submitFreeRegistration())
            .thenAnswer((_) async {});
        return buildBloc();
      },
      act: (bloc) => bloc.add(const RegistrationFeeSubmitted()),
      verify: (bloc) {
        expect(bloc.state.paymentStatus.isSuccess, isTrue);
        verify(() => userRepository.submitFreeRegistration()).called(1);
        verifyNever(() => paymentService.pay(const RegistrationPayment()));
      },
    );

    blocTest<RegistrationFeeBloc, RegistrationFeeState>(
      'emits failure carrying ApiException when the free submit is refused',
      build: () {
        when(() => adminSettingsCubit.getRegistrationFee(UserRole.guard))
            .thenReturn(0);
        when(() => userRepository.submitFreeRegistration())
            .thenThrow(ApiException('Fee is due'));
        return buildBloc();
      },
      act: (bloc) => bloc.add(const RegistrationFeeSubmitted()),
      expect: () => [
        const RegistrationFeeState(paymentStatus: ApiState.loading()),
        predicate<RegistrationFeeState>(
          (s) =>
              s.paymentStatus.isFailure &&
              (s.paymentStatus.errorOrNull as ApiException?)?.message ==
                  'Fee is due',
        ),
      ],
    );

    blocTest<RegistrationFeeBloc, RegistrationFeeState>(
      'Started shows the price of a gateway that has its own',
      build: () {
        when(() => paymentService.priceLabel(const RegistrationPayment()))
            .thenAnswer((_) async => '₹4,999.00');
        return buildBloc();
      },
      act: (bloc) => bloc.add(const RegistrationFeeStarted()),
      expect: () => const [RegistrationFeeState(priceLabel: '₹4,999.00')],
    );

    blocTest<RegistrationFeeBloc, RegistrationFeeState>(
      'Started keeps the admin fee when the price cannot be loaded',
      build: () {
        when(() => paymentService.priceLabel(const RegistrationPayment()))
            .thenThrow(ApiException('offline'));
        return buildBloc();
      },
      act: (bloc) => bloc.add(const RegistrationFeeStarted()),
      expect: () => const <RegistrationFeeState>[],
    );
  });
}
