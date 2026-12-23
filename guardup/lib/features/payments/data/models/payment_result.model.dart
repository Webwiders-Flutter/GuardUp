/// How a checkout ended when it did not fail; a failure is an `ApiException`.
class PaymentResult {
  /// The user paid. The server confirms it a moment later.
  const PaymentResult.paid({this.paymentId, this.promotionId})
    : cancelled = false;

  /// The user closed the checkout without paying.
  const PaymentResult.cancelled()
    : cancelled = true,
      paymentId = null,
      promotionId = null;

  final bool cancelled;

  /// The gateway's own id of the payment (`transactions.gateway_id`).
  final String? paymentId;

  /// Only for an ad: the id it has once the server published it.
  final String? promotionId;
}
