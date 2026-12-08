import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/providers/supabase/supabase.provider.dart';
import '/core/services/file_storage/file_storage.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/shared/states/pagination.state.dart';
import '../data/models/report_message.model.dart';
import '../data/models/user_report.model.dart';
import '../data/models/user_report_filters.model.dart';
import '../data/repositories/user_report.repository.dart';
import '../presentation/controllers/user_report.controller.dart';
import '../presentation/controllers/user_report_review.controller.dart';

final userReportRepositoryProvider = Provider<UserReportRepository>((ref) {
  return UserReportRepository(
    ref.watch(supabaseClientProvider),
    ref.watch(fileStorageServiceProvider),
  );
});

/// Admin listing of reports for one filter chip, optionally for one booking.
final userReportControllerProvider =
    AsyncNotifierProvider.family<
      UserReportController,
      PaginationState<UserReportModel>,
      UserReportListKey
    >(UserReportController.new);

/// One report with both parties and its booking.
final userReportDetailsProvider = FutureProvider.autoDispose
    .family<UserReportModel, String>((ref, reportId) {
      return asyncHandler(
        () => ref.read(userReportRepositoryProvider).getDetails(reportId),
      );
    });

/// Changes the status and note of one report.
final userReportReviewControllerProvider = AsyncNotifierProvider.autoDispose
    .family<UserReportReviewController, void, String>(
      UserReportReviewController.new,
    );

final reportedMessagesProvider = FutureProvider.autoDispose
    .family<List<ReportMessageModel>, String>((ref, reportId) {
      return asyncHandler(
        () => ref
            .read(userReportRepositoryProvider)
            .getReportedMessages(reportId),
      );
    });

final liveChatMessagesProvider = FutureProvider.autoDispose
    .family<List<ReportMessageModel>, String>((ref, bookingId) {
      return asyncHandler(
        () => ref.read(userReportRepositoryProvider).getLiveMessages(bookingId),
      );
    });

final chatImageUrlProvider = FutureProvider.autoDispose.family<String, String>((
  ref,
  path,
) {
  return asyncHandler(
    () => ref.read(userReportRepositoryProvider).getImageUrl(path),
  );
});

/// Other reports against the same account.
final relatedReportsProvider = FutureProvider.autoDispose
    .family<
      ({List<UserReportModel> data, int total}),
      ({String userId, String excludeId})
    >((ref, key) {
      return asyncHandler(
        () => ref
            .read(userReportRepositoryProvider)
            .getAgainst(key.userId, excludeId: key.excludeId),
      );
    });

/// How many reports a booking has.
final bookingReportCountProvider = FutureProvider.autoDispose
    .family<int, String>((ref, bookingId) {
      return asyncHandler(
        () => ref.read(userReportRepositoryProvider).countForBooking(bookingId),
      );
    });
