import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/error/api_exception.dart';
import '../models/payment_request.model.dart';
import '../models/payment_result.model.dart';
import 'payment_gateway.service.dart';

/// Stripe PaymentSheet checkout backed by the `create-payment-intent` Supabase
/// Edge Function. `stripe-webhook` confirms the payment.
class StripePaymentGateway implements PaymentGateway {
  StripePaymentGateway(this._client);

  final SupabaseClient _client;

  @override
  String get name => 'Stripe';

  /// Always `null`: the Edge Function charges GuardUp's own price.
  @override
  Future<String?> priceLabel(PaymentRequest request) async => null;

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

  @override
  Future<PaymentResult> pay(PaymentRequest request) async {
    final data = await _createPaymentIntent(request.toJson());
    if (data is! Map<String, dynamic>) {
      throw ApiException(
        'Unexpected payment response from server.',
        type: ApiErrorType.server,
      );
    }

    final clientSecret = data['clientSecret'] as String?;
    final ephemeralKey = data['ephemeralKey'] as String?;
    final customerId = data['customerId'] as String?;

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
      return PaymentResult.paid(
        paymentId: data['paymentIntentId'] as String?,
        promotionId: data['promotionId'] as String?,
      );
    } on StripeException catch (e, stackTrace) {
      if (e.error.code == FailureCode.Canceled) {
        return const PaymentResult.cancelled();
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
