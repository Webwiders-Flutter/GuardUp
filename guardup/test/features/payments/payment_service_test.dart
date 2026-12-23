import 'package:flutter_test/flutter_test.dart';
import 'package:guardup/features/payments/data/models/payment_request.model.dart';
import 'package:guardup/features/payments/data/models/payment_result.model.dart';
import 'package:guardup/features/payments/data/services/payment.service.dart';
import 'package:guardup/features/payments/data/services/payment_gateway.service.dart';
import 'package:guardup/features/promotions/data/models/promotion_request.model.dart';

class _FakeGateway implements PaymentGateway {
  _FakeGateway(this.name);

  @override
  final String name;

  @override
  Future<PaymentResult> pay(PaymentRequest request) async =>
      PaymentResult.paid(paymentId: name);

  @override
  Future<String?> priceLabel(PaymentRequest request) async => 'price of $name';
}

void main() {
  final service = PaymentService(
    registration: _FakeGateway('registration'),
    promotion: _FakeGateway('promotion'),
    booking: _FakeGateway('booking'),
    membership: _FakeGateway('membership'),
  );

  const requests = <String, PaymentRequest>{
    'registration': RegistrationPayment(),
    'promotion': PromotionPayment(PromotionRequest(title: 'Ad')),
    'booking': BookingPayment('bk_1'),
    'membership': MembershipPayment('p1'),
  };

  for (final MapEntry(key: gateway, value: request) in requests.entries) {
    test('a $gateway payment goes to its own gateway', () async {
      expect((await service.pay(request)).paymentId, gateway);
      expect(await service.priceLabel(request), 'price of $gateway');
      expect(service.gatewayName(request), gateway);
    });
  }
}
