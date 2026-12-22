import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/repositories/transaction.repository.dart';

/// Loads and exposes the current user's wallet balance (computed by the
/// database; money reserved by a pending withdrawal is already taken out).
class WalletBalanceCubit extends Cubit<ApiState<double>> {
  WalletBalanceCubit(this._repository, {required this.getUserId})
    : super(const ApiState.initial());

  final TransactionRepository _repository;
  final String? Function() getUserId;

  Future<void> load() async {
    final userId = getUserId();
    if (userId == null || userId.isEmpty) {
      emit(const ApiState.success(0.0));
      return;
    }

    emit(const ApiState.loading());

    try {
      final balance = await asyncHandler(() => _repository.getBalance());
      emit(ApiState.success(balance));
    } on ApiException catch (e) {
      emit(ApiState.failure(e.message, error: e));
    }
  }
}
