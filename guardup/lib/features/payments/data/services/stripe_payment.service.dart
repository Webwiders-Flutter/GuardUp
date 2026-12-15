import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/json_keys.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/datetime.extension.dart';

/// Result returned by [StripePaymentService.payForBooking].
class StripePaymentResult {
  const StripePaymentResult({
    required this.succeeded,
    this.cancelled = false,
    this.paymentIntentId,
    this.amount,
    this.currency,
  });

  final bool succeeded;
  final bool cancelled;
  final String? paymentIntentId;
  final double? amount;
  final String? currency;
}

/// Handles Stripe PaymentSheet checkout backed by the `create-payment-intent`
/// Supabase Edge Function.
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

  /// Creates a PaymentIntent for a company ad running from [startDate] to
  /// [endDate] and presents Stripe PaymentSheet. The server prices the days.
  Future<StripePaymentResult> payForPromotion({
    required DateTime startDate,
    required DateTime endDate,
  }) {
    return _checkout({
      'referenceType': 'promotion',
      JsonKeys.startDate: startDate.yyyyMMdd,
      JsonKeys.endDate: endDate.yyyyMMdd,
    });
  }

  Future<StripePaymentResult> _checkout(Map<String, dynamic> body) async {
    final response = await _client.functions.invoke(
      'create-payment-intent',
      body: body,
    );

    if (response.status >= 400) {
      final data = response.data;
      final message = data is Map && data['error'] is String
          ? data['error'] as String
          : 'Failed to initialize payment.';
      throw ApiException(
        message,
        statusCode: response.status,
        type: ApiErrorType.server,
      );
    }

    final data = response.data;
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
