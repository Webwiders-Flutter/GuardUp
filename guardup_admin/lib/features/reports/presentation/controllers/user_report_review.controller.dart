import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/utils/callback/async_callback.handler.dart';
import '../../data/enums/user_report_status.enum.dart';
import '../../di/user_report.providers.dart';

/// Moves the report [reportId] to another status and reloads its details and
/// the listings.
class UserReportReviewController extends AsyncNotifier<void> {
  UserReportReviewController(this.reportId);

  final String reportId;

  @override
  FutureOr<void> build() {}

  /// Returns whether the change was saved; on failure [state] has the error.
  Future<bool> moveTo(UserReportStatus status, {String? adminNote}) async {
    if (state.isLoading) return false;
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => asyncHandler(
        () => ref
            .read(userReportRepositoryProvider)
            .updateStatus(reportId, status, adminNote: adminNote),
      ),
    );
    if (state.hasError) return false;
    ref.invalidate(userReportDetailsProvider(reportId));
    // The report may have moved to another filter chip.
    ref.invalidate(userReportControllerProvider);
    return true;
  }
}
