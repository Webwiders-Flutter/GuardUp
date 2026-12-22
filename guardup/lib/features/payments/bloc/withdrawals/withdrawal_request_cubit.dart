import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/withdrawal.repository.dart';

/// Submits one withdrawal request. Success carries the new request id; a
/// failure carries the server's message (e.g. a request is already pending).
class WithdrawalRequestCubit extends Cubit<ApiState<String>> {
  WithdrawalRequestCubit(this._repository) : super(const ApiState.initial());

  final WithdrawalRepository _repository;

  /// Whether the user already has a request waiting for the admin. A failed
  /// check counts as "no": the server checks again when the request is sent.
  Future<bool> hasPending() async {
    try {
      return await asyncHandler(_repository.hasPending);
    } on ApiException {
      return false;
    }
  }

  Future<void> submit(String bankAccountId) async {
    if (state.isLoading) return;
    emit(const ApiState.loading());
    try {
      final id = await asyncHandler(() => _repository.request(bankAccountId));
      emit(ApiState.success(id));
    } on ApiException catch (e) {
      emit(ApiState.failure(e.message, error: e));
    }
  }
}
