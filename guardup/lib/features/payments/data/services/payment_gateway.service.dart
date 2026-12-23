import '../models/payment_request.model.dart';
import '../models/payment_result.model.dart';

/// Contract of a way to pay (Stripe now, the app stores later).
///
/// A gateway only takes the payment. It never records one: the server does, a
/// moment later (see documentation/payments.md).
abstract interface class PaymentGateway {
  /// The name shown to the user, e.g. 'Stripe'.
  String get name;

  /// Opens the checkout for [request]. Returns a cancelled result when the user
  /// closes it, and throws an `ApiException` with the reason when it fails.
  Future<PaymentResult> pay(PaymentRequest request);

  /// The price this gateway charges for [request], ready to show, or `null` when
  /// it charges GuardUp's own price.
  Future<String?> priceLabel(PaymentRequest request);
}
