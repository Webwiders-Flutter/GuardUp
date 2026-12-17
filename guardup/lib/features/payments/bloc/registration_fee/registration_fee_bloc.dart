import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/features/auth/data/enums/user_role.enum.dart';
import '/features/auth/data/repositories/user.repository.dart';
import '/features/settings/bloc/admin_settings_cubit.dart';
import '../../data/enums/transaction_reason.enum.dart';
import '../../data/enums/transaction_reference_type.enum.dart';
import '../../data/enums/transaction_type.enum.dart';
import '../../data/models/transaction.model.dart';
import '../../data/services/stripe_payment.service.dart';
import 'registration_fee_event.dart';
import 'registration_fee_state.dart';

export 'registration_fee_event.dart';
export 'registration_fee_state.dart';

/// Handles the one-time registration fee payment flow using the configured
/// role fee from [AdminSettingsCubit], Stripe PaymentSheet, and [UserRepository].
class RegistrationFeeBloc
    extends Bloc<RegistrationFeeEvent, RegistrationFeeState> {
  RegistrationFeeBloc({
    required this.adminSettingsCubit,
    required this.userRepository,
    required this.stripePaymentService,
    required this.role,
    required this.getCurrentUserId,
    this.onPaymentRecorded,
  }) : super(const RegistrationFeeState()) {
    on<RegistrationFeeSubmitted>(_onSubmitted, transformer: droppable());
  }

  final AdminSettingsCubit adminSettingsCubit;
  final UserRepository userRepository;
  final StripePaymentService stripePaymentService;
  final UserRole role;
  final String? Function() getCurrentUserId;
  final void Function()? onPaymentRecorded;

  double get currentFee => adminSettingsCubit.getRegistrationFee(role);

  Future<void> _onSubmitted(
    RegistrationFeeSubmitted event,
    Emitter<RegistrationFeeState> emit,
  ) async {
    final userId = getCurrentUserId();
    if (userId == null || userId.isEmpty) {
      emit(
        state.copyWith(
          paymentStatus: const ApiState.failure(
            'Your session has expired. Please sign in again.',
          ),
        ),
      );
      return;
    }

    emit(state.copyWith(paymentStatus: const ApiState.loading()));

    try {
      final feeAmount = currentFee;
      final now = DateTime.now();
      var paymentId = 'free_registration_${now.millisecondsSinceEpoch}';

      if (feeAmount > 0) {
        final result = await asyncHandler(
          () => stripePaymentService.payForRegistration(),
        );
        if (result.cancelled) {
          emit(state.copyWith(paymentStatus: const ApiState.initial()));
          return;
        }
        paymentId = result.paymentIntentId ?? paymentId;
      }

      await asyncHandler(
        () => userRepository.recordRegistrationPayment(
          userId: userId,
          paymentId: paymentId,
          referenceId: paymentId,
          amount: feeAmount,
          paidAt: now,
        ),
      );

      onPaymentRecorded?.call();

      final transaction = TransactionModel(
        id: paymentId,
        referenceId: userId,
        referenceType: TransactionReferenceType.registration,
        reason: TransactionReason.registrationPayment,
        amount: feeAmount,
        type: TransactionType.debit,
        title: TransactionReason.registrationPayment.label,
        gateway: feeAmount > 0 ? 'Stripe' : 'Free',
        dateTime: now,
      );

      emit(state.copyWith(paymentStatus: ApiState.success(transaction)));
    } on ApiException catch (e) {
      emit(
        state.copyWith(paymentStatus: ApiState.failure(e.message, error: e)),
      );
    }
  }
}
