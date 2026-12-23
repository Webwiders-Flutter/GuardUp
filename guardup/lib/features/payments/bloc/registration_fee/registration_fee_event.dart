import 'package:equatable/equatable.dart';

/// Events dispatched to [RegistrationFeeBloc].
sealed class RegistrationFeeEvent extends Equatable {
  const RegistrationFeeEvent();

  @override
  List<Object?> get props => [];
}

/// Loads the price the payment gateway charges.
final class RegistrationFeeStarted extends RegistrationFeeEvent {
  const RegistrationFeeStarted();
}

/// Processes the registration fee payment and submits the account for review.
final class RegistrationFeeSubmitted extends RegistrationFeeEvent {
  const RegistrationFeeSubmitted();
}
