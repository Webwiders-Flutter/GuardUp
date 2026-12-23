import 'package:equatable/equatable.dart';

import '/core/state/api_state.dart';
import '../../data/models/transaction.model.dart';

/// Immutable state for [RegistrationFeeBloc].
final class RegistrationFeeState extends Equatable {
  const RegistrationFeeState({
    this.paymentStatus = const ApiState.initial(),
    this.priceLabel,
  });

  final ApiState<TransactionModel> paymentStatus;

  /// The price the gateway charges, or `null` for the fee set by the admin.
  final String? priceLabel;

  RegistrationFeeState copyWith({
    ApiState<TransactionModel>? paymentStatus,
    String? priceLabel,
  }) {
    return RegistrationFeeState(
      paymentStatus: paymentStatus ?? this.paymentStatus,
      priceLabel: priceLabel ?? this.priceLabel,
    );
  }

  @override
  List<Object?> get props => [paymentStatus, priceLabel];
}
