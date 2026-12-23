import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/features/payments/data/models/payment_request.model.dart';
import 'package:guardup/features/payments/data/services/stripe_payment_gateway.service.dart';
import 'package:guardup/features/promotions/data/models/promotion_request.model.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockFunctionsClient extends Mock implements FunctionsClient {}

void main() {
  late _MockFunctionsClient functions;
  late StripePaymentGateway gateway;

  setUp(() {
    final client = _MockSupabaseClient();
    functions = _MockFunctionsClient();
    when(() => client.functions).thenReturn(functions);
    gateway = StripePaymentGateway(client);
  });

  void answerWith(FunctionException error) =>
      when(() => functions.invoke(any(), body: any(named: 'body')))
          .thenThrow(error);

  test('a refused payment shows the reason of the server', () async {
    answerWith(
      const FunctionException(
        status: 409,
        details: {'error': 'The price of this booking has changed.'},
        reasonPhrase: 'Conflict',
      ),
    );

    await expectLater(
      gateway.pay(const BookingPayment('bk_1')),
      throwsA(
        isA<ApiException>()
            .having(
              (e) => e.message,
              'message',
              'The price of this booking has changed.',
            )
            .having((e) => e.type, 'type', ApiErrorType.validation),
      ),
    );
  });

  test('a server error does not show its technical text', () async {
    answerWith(
      const FunctionException(
        status: 500,
        details: {'error': 'relation "x" does not exist'},
      ),
    );

    await expectLater(
      gateway.pay(const BookingPayment('bk_1')),
      throwsA(isA<FunctionException>()),
    );
  });

  final bodies = <PaymentRequest, Map<String, dynamic>>{
    const RegistrationPayment(): {'referenceType': 'registration'},
    const BookingPayment('bk_1'): {
      'referenceType': 'booking',
      'bookingId': 'bk_1',
    },
    const MembershipPayment('p1'): {
      'referenceType': 'membership',
      'planId': 'p1',
    },
    PromotionPayment(
      PromotionRequest(
        title: 'Ad',
        companyId: 'c1',
        startDate: DateTime(2026, 12, 20),
        endDate: DateTime(2026, 12, 22),
      ),
    ): {
      'referenceType': 'promotion',
      'title': 'Ad',
      'banner_url': null,
      'description': null,
      'company_id': 'c1',
      'start_date': '2026-12-20',
      'end_date': '2026-12-22',
    },
  };

  for (final MapEntry(key: request, value: body) in bodies.entries) {
    test(
      '${body['referenceType']} sends what create-payment-intent reads',
      () async {
        answerWith(const FunctionException(status: 500));

        await expectLater(gateway.pay(request), throwsA(anything));

        final sent = verify(
          () => functions.invoke(
            'create-payment-intent',
            body: captureAny(named: 'body'),
          ),
        ).captured.single;
        expect(sent, body);
      },
    );
  }

  test('Stripe charges the price GuardUp shows', () async {
    expect(gateway.name, 'Stripe');
    expect(await gateway.priceLabel(const RegistrationPayment()), isNull);
  });
}
