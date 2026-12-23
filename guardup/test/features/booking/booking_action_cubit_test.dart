import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/booking/bloc/booking_action/booking_action_cubit.dart';
import 'package:guardup/features/booking/data/enums/booking_status.enum.dart';
import 'package:guardup/features/booking/data/models/booking.model.dart';
import 'package:guardup/features/booking/data/models/create_booking_request.model.dart';
import 'package:guardup/features/booking/data/repositories/booking.repository.dart';
import 'package:guardup/features/payments/data/models/payment_request.model.dart';
import 'package:guardup/features/payments/data/models/payment_result.model.dart';
import 'package:guardup/features/payments/data/services/payment.service.dart';
import 'package:mocktail/mocktail.dart';

class _MockBookingRepository extends Mock implements BookingRepository {}

class _MockPaymentService extends Mock implements PaymentService {}

void main() {
  late _MockBookingRepository repository;
  late _MockPaymentService paymentService;
  late BookingActionCubit cubit;

  final sampleBooking = BookingModel(
    id: 'bk_1',
    bookingNumber: 'BK-12345678',
    customerId: 'cust_1',
    bodyguardIds: const ['bg_1'],
    hourlyRates: const [60.0],
    calculatedDuration: 2.0,
    subtotalAmount: 120.0,
    totalAmount: 120.0,
    status: BookingStatus.paymentPending,
    createdAt: DateTime(2026, 11, 30),
  );
  final paidBooking = sampleBooking.copyWith(status: BookingStatus.pending);

  final sampleRequest = CreateBookingRequest(
    customerId: 'cust_1',
    bodyguardIds: const ['bg_1'],
    calculatedDuration: 2.0,
    hourlyRates: const [60.0],
    subtotalAmount: 120.0,
    totalAmount: 120.0,
    slots: [
      CreateBookingSlotRequest(
        bodyguardId: 'bg_1',
        startDate: DateTime(2026, 11, 30),
        endDate: DateTime(2026, 11, 30),
        startTime: '10:00:00',
        endTime: '12:00:00',
        hours: 2.0,
      ),
    ],
  );

  setUpAll(() {
    registerFallbackValue(sampleRequest);
    registerFallbackValue(BookingStatus.pending);
  });

  setUp(() {
    repository = _MockBookingRepository();
    paymentService = _MockPaymentService();
    cubit = BookingActionCubit(
      repository,
      paymentService,
      pollInterval: Duration.zero,
    );
  });

  tearDown(() async => cubit.close());

  group('BookingActionCubit', () {
    test('createBooking waits until the server marked it as paid', () async {
      when(() => repository.createBooking(any()))
          .thenAnswer((_) async => sampleBooking);
      when(() => paymentService.pay(const BookingPayment('bk_1')))
          .thenAnswer((_) async => const PaymentResult.paid());
      var looks = 0;
      when(() => repository.getDetails('bk_1'))
          .thenAnswer((_) async => ++looks == 2 ? paidBooking : sampleBooking);

      final states = <ApiState<BookingModel>>[];
      final sub = cubit.stream.listen(states.add);

      await cubit.createBooking(sampleRequest);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(states, [
        const ApiState<BookingModel>.loading(),
        ApiState<BookingModel>.success(paidBooking),
      ]);
      verifyNever(() => repository.deletePaymentPendingBooking(any()));
    });

    test(
      'createBooking keeps a paid booking when the server is slow',
      () async {
        when(() => repository.createBooking(any()))
            .thenAnswer((_) async => sampleBooking);
        when(() => paymentService.pay(const BookingPayment('bk_1')))
            .thenAnswer((_) async => const PaymentResult.paid());
        when(() => repository.getDetails('bk_1'))
            .thenThrow(ApiException('offline'));

        await cubit.createBooking(sampleRequest);

        expect(cubit.state, ApiState<BookingModel>.success(sampleBooking));
        verifyNever(() => repository.deletePaymentPendingBooking(any()));
      },
    );

    test('createBooking removes the booking when checkout is closed', () async {
      when(() => repository.createBooking(any()))
          .thenAnswer((_) async => sampleBooking);
      when(() => paymentService.pay(const BookingPayment('bk_1')))
          .thenAnswer((_) async => const PaymentResult.cancelled());
      when(() => repository.deletePaymentPendingBooking('bk_1'))
          .thenAnswer((_) async {});

      await cubit.createBooking(sampleRequest);

      expect(cubit.state, const ApiState<BookingModel>.initial());
      verify(() => repository.deletePaymentPendingBooking('bk_1')).called(1);
      verifyNever(() => repository.getDetails(any()));
    });

    test(
      'createBooking emits failure carrying ApiException on error',
      () async {
        final error = ApiException('Insert failed');
        when(() => repository.createBooking(any())).thenThrow(error);

        final states = <ApiState<BookingModel>>[];
        final sub = cubit.stream.listen(states.add);

        await cubit.createBooking(sampleRequest);
        await Future<void>.delayed(Duration.zero);
        await sub.cancel();

        expect(states.length, 2);
        expect(states.first, const ApiState<BookingModel>.loading());
        expect(states.last.errorOrNull, error);
      },
    );
  });
}
