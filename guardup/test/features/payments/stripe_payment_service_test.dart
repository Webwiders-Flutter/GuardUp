import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/core/error/api_exception.dart';
import 'package:guardup/features/payments/data/services/stripe_payment.service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockFunctionsClient extends Mock implements FunctionsClient {}

void main() {
  late _MockFunctionsClient functions;
  late StripePaymentService service;

  setUp(() {
    final client = _MockSupabaseClient();
    functions = _MockFunctionsClient();
    when(() => client.functions).thenReturn(functions);
    service = StripePaymentService(client);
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
      service.payForBooking('bk_1'),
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
      service.payForBooking('bk_1'),
      throwsA(isA<FunctionException>()),
    );
  });
}
