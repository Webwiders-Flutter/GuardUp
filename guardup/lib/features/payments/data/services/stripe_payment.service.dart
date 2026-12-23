import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/error/api_exception.dart';
import '/features/promotions/data/models/promotion_request.model.dart';

/// What a checkout of [StripePaymentService] ended with.
class StripePaymentResult {
  const StripePaymentResult({
    required this.succeeded,
    this.cancelled = false,
    this.paymentIntentId,
    this.amount,
    this.currency,
    this.promotionId,
  });

  final bool succeeded;
  final bool cancelled;
  final String? paymentIntentId;
  final double? amount;
  final String? currency;

  /// Only for an ad: the id it has once the webhook published it.
  final String? promotionId;
}

/// Handles Stripe PaymentSheet checkout backed by the `create-payment-intent`
/// Supabase Edge Function.
///
/// The app never records a payment: `stripe-webhook` does, a moment later (see
/// documentation/payments.md). Use `waitForRecord` to wait for the result.
class StripePaymentService {
  StripePaymentService(this._client);

  final SupabaseClient _client;

  /// Creates a PaymentIntent for [bookingId] and presents Stripe PaymentSheet.
  ///
  /// Returns [StripePaymentResult] with `cancelled: true` if the user closed
  /// the sheet without completing payment, or `succeeded: true` on completion.
  Future<StripePaymentResult> payForBooking(String bookingId) {
    return _checkout({'referenceType': 'booking', 'bookingId': bookingId});
  }

  /// Creates a PaymentIntent for the monthly price of the membership plan
  /// [planId] and presents Stripe PaymentSheet. The server prices the plan and
  /// the webhook creates the membership once the payment succeeds.
  Future<StripePaymentResult> payForMembership(String planId) {
    return _checkout({'referenceType': 'membership', 'planId': planId});
  }

  /// Creates a PaymentIntent for the current guard/company registration fee
  /// and presents Stripe PaymentSheet.
  Future<StripePaymentResult> payForRegistration() {
    return _checkout({'referenceType': 'registration'});
  }

  /// Creates a PaymentIntent for the company's ad [request] and presents Stripe
  /// PaymentSheet. The server prices the days and the webhook publishes the ad
  /// as [StripePaymentResult.promotionId] once the payment succeeds.
  Future<StripePaymentResult> payForPromotion(PromotionRequest request) {
    return _checkout({'referenceType': 'promotion', ...request.toJson()});
  }

  /// The answer of `create-payment-intent`. A refusal (4xx) has a reason for the
  /// user, e.g. that the price changed; other errors are left to `asyncHandler`.
  Future<dynamic> _createPaymentIntent(Map<String, dynamic> body) async {
    try {
      final response = await _client.functions.invoke(
        'create-payment-intent',
        body: body,
      );
      return response.data;
    } on FunctionException catch (e, stackTrace) {
      final details = e.details;
      final reason = details is Map ? details['error'] : null;
      if (e.status >= 500 || reason is! String) rethrow;
      throw ApiException(
        reason,
        statusCode: e.status,
        type: ApiErrorType.validation,
        raw: e,
        stackTrace: stackTrace,
      );
    }
  }

  Future<StripePaymentResult> _checkout(Map<String, dynamic> body) async {
    final data = await _createPaymentIntent(body);
    if (data is! Map<String, dynamic>) {
      throw ApiException(
        'Unexpected payment response from server.',
        type: ApiErrorType.server,
      );
    }

    final clientSecret = data['clientSecret'] as String?;
    final paymentIntentId = data['paymentIntentId'] as String?;
    final ephemeralKey = data['ephemeralKey'] as String?;
    final customerId = data['customerId'] as String?;
    final amount = (data['amount'] as num?)?.toDouble();
    final currency = data['currency'] as String?;

    if (clientSecret == null || clientSecret.isEmpty) {
      throw ApiException(
        'Missing payment client secret.',
        type: ApiErrorType.server,
      );
    }

    await Stripe.instance.initPaymentSheet(
      paymentSheetParameters: SetupPaymentSheetParameters(
        merchantDisplayName: 'GuardUp',
        paymentIntentClientSecret: clientSecret,
        customerId: customerId,
        customerEphemeralKeySecret: ephemeralKey,
      ),
    );

    try {
      await Stripe.instance.presentPaymentSheet();
      return StripePaymentResult(
        succeeded: true,
        paymentIntentId: paymentIntentId,
        amount: amount,
        currency: currency,
        promotionId: data['promotionId'] as String?,
      );
    } on StripeException catch (e, stackTrace) {
      if (e.error.code == FailureCode.Canceled) {
        return StripePaymentResult(
          succeeded: false,
          cancelled: true,
          paymentIntentId: paymentIntentId,
          amount: amount,
          currency: currency,
        );
      }
      throw ApiException(
        e.error.localizedMessage ?? e.error.message ?? 'Payment failed.',
        type: ApiErrorType.validation,
        raw: e,
        stackTrace: stackTrace,
      );
    }
  }
}
