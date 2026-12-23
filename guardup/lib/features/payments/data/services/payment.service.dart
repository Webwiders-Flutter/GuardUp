import '../models/payment_request.model.dart';
import '../models/payment_result.model.dart';
import 'payment_gateway.service.dart';

/// The one place the app pays through. Sends each kind of payment to the
/// gateway it was given for it, so callers never know which one is used.
class PaymentService {
  const PaymentService({
    required this.registration,
    required this.promotion,
    required this.booking,
    required this.membership,
  });

  final PaymentGateway registration;
  final PaymentGateway promotion;
  final PaymentGateway booking;
  final PaymentGateway membership;

  Future<PaymentResult> pay(PaymentRequest request) =>
      _gatewayFor(request).pay(request);

  /// See [PaymentGateway.priceLabel].
  Future<String?> priceLabel(PaymentRequest request) =>
      _gatewayFor(request).priceLabel(request);

  /// The name of the gateway that takes [request], e.g. 'Stripe'.
  String gatewayName(PaymentRequest request) => _gatewayFor(request).name;

  PaymentGateway _gatewayFor(PaymentRequest request) => switch (request) {
    RegistrationPayment() => registration,
    PromotionPayment() => promotion,
    BookingPayment() => booking,
    MembershipPayment() => membership,
  };
}
