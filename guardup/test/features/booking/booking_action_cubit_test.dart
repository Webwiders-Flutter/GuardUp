import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/core/state/api_state.dart';
import 'package:guardup/features/booking/bloc/booking_action/booking_action_cubit.dart';
import 'package:guardup/features/booking/data/enums/booking_status.enum.dart';
import 'package:guardup/features/booking/data/models/booking.model.dart';
import 'package:guardup/features/booking/data/models/create_booking_request.model.dart';
import 'package:guardup/features/booking/data/repositories/booking.repository.dart';
import 'package:guardup/features/payments/data/services/stripe_payment.service.dart';
import 'package:mocktail/mocktail.dart';

class _MockBookingRepository extends Mock implements BookingRepository {}

class _MockStripePaymentService extends Mock implements StripePaymentService {}

void main() {
  late _MockBookingRepository repository;
  late _MockStripePaymentService stripePaymentService;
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
    status: BookingStatus.pending,
    createdAt: DateTime(2026, 11, 30),
  );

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
    stripePaymentService = _MockStripePaymentService();
    cubit = BookingActionCubit(repository, stripePaymentService);
  });

  tearDown(() async => cubit.close());

  group('BookingActionCubit', () {
    test('createBooking emits loading then success', () async {
      when(() => repository.createBooking(any()))
          .thenAnswer((_) async => sampleBooking);
      when(() => stripePaymentService.payForBooking(any()))
          .thenAnswer((_) async => const StripePaymentResult(succeeded: true));

      final states = <ApiState<BookingModel>>[];
      final sub = cubit.stream.listen(states.add);

      await cubit.createBooking(sampleRequest);
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();

      expect(states, [
        const ApiState<BookingModel>.loading(),
        ApiState<BookingModel>.success(sampleBooking),
      ]);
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
