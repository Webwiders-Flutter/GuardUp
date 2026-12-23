import 'package:bloc_concurrency/bloc_concurrency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_durations.dart';
import '/core/error/api_exception.dart';
import '/core/logger/app_logger.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/core/utils/callback/wait_for_record.dart';
import '/features/auth/data/enums/user_role.enum.dart';
import '/features/auth/data/repositories/user.repository.dart';
import '/features/settings/bloc/admin_settings_cubit.dart';
import '../../data/enums/transaction_reason.enum.dart';
import '../../data/enums/transaction_reference_type.enum.dart';
import '../../data/enums/transaction_type.enum.dart';
import '../../data/models/payment_request.model.dart';
import '../../data/models/transaction.model.dart';
import '../../data/services/payment.service.dart';
import 'registration_fee_event.dart';
import 'registration_fee_state.dart';

export 'registration_fee_event.dart';
export 'registration_fee_state.dart';

/// Handles the one-time registration fee: takes the payment, then waits until
/// the payment webhook has submitted the account for review. Without a fee the
/// account is submitted directly.
class RegistrationFeeBloc
    extends Bloc<RegistrationFeeEvent, RegistrationFeeState> {
  RegistrationFeeBloc({
    required this.adminSettingsCubit,
    required this.userRepository,
    required this.paymentService,
    required this.role,
    required this.getCurrentUserId,
    this.onPaymentRecorded,
    this.pollInterval = AppDurations.poll,
  }) : super(const RegistrationFeeState()) {
    on<RegistrationFeeStarted>(_onStarted);
    on<RegistrationFeeSubmitted>(_onSubmitted, transformer: droppable());
  }

  static const _payment = RegistrationPayment();

  final AdminSettingsCubit adminSettingsCubit;
  final UserRepository userRepository;
  final PaymentService paymentService;
  final UserRole role;
  final String? Function() getCurrentUserId;
  final void Function()? onPaymentRecorded;

  /// Time between two looks for what the webhook writes.
  final Duration pollInterval;

  double get currentFee => adminSettingsCubit.getRegistrationFee(role);

  /// Who takes the payment, e.g. 'Stripe'.
  String get gatewayName => paymentService.gatewayName(_payment);

  /// Without the gateway's price the screen keeps showing [currentFee]; the
  /// checkout itself always shows what is charged.
  Future<void> _onStarted(
    RegistrationFeeStarted event,
    Emitter<RegistrationFeeState> emit,
  ) async {
    try {
      final priceLabel = await asyncHandler(
        () => paymentService.priceLabel(_payment),
      );
      emit(state.copyWith(priceLabel: priceLabel));
    } on ApiException catch (e) {
      AppLogger.w('Registration price not loaded', error: e);
    }
  }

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
        final result = await asyncHandler(() => paymentService.pay(_payment));
        if (result.cancelled) {
          emit(state.copyWith(paymentStatus: const ApiState.initial()));
          return;
        }
        paymentId = result.paymentId ?? paymentId;
        await waitForRecord(
          () async =>
              await userRepository.isSubmittedForReview(userId) ? true : null,
          interval: pollInterval,
        );
      } else {
        await asyncHandler(userRepository.submitFreeRegistration);
      }

      onPaymentRecorded?.call();

      final transaction = TransactionModel(
        id: paymentId,
        referenceId: userId,
        referenceType: TransactionReferenceType.registration,
        reason: TransactionReason.registrationPayment,
        amount: feeAmount,
        type: TransactionType.debit,
        title: TransactionReason.registrationPayment.label,
        gateway: feeAmount > 0 ? gatewayName : 'Free',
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
