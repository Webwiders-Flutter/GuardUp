import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/error/api_exception.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/create_user_report_request.model.dart';
import '../../data/repositories/user_report.repository.dart';

/// Submits one report.
class ReportUserCubit extends Cubit<ApiState<void>> {
  ReportUserCubit(this._repository) : super(const ApiState.initial());

  final UserReportRepository _repository;

  Future<void> submit(CreateUserReportRequest request) async {
    if (state.isLoading || state.isSuccess) return;
    emit(const ApiState.loading());
    try {
      await asyncHandler(() => _repository.submit(request));
      if (!isClosed) emit(const ApiState.success(null));
    } on ApiException catch (e) {
      if (!isClosed) emit(ApiState.failure(e.message, error: e));
    }
  }
}
