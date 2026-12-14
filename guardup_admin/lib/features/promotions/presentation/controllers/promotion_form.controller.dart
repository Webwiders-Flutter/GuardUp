import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '/core/constants/api/storage_buckets.dart';
import '/core/constants/app_constants.dart';
import '/core/constants/app_durations.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/file_object.extension.dart';
import '/core/logger/app_logger.dart';
import '/core/providers/supabase/supabase.provider.dart';
import '/core/services/file_storage/file_storage.dart';
import '/core/services/file_storage/file_upload_request.model.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/features/users/data/models/company.model.dart';
import '/shared/states/pagination.state.dart';
import '../../data/models/ad_run.model.dart';
import '../../data/models/promotion_request.model.dart';
import '../../di/promotion.providers.dart';

/// Publishes an ad for a company and serves the form's company picker.
class PromotionFormController extends AsyncNotifier<void> {
  PaginationState<CompanyModel> _companies = const PaginationState();
  String _search = '';

  /// Only the answer to the latest company request is kept.
  int _requestId = 0;

  /// While a first page is on its way, there is no next page to ask for.
  bool _isRestarting = false;

  @override
  FutureOr<void> build() {}

  /// The companies matching [search]: the first page again when [refresh] or
  /// the search changes, else the next page.
  Future<PaginationState<CompanyModel>> loadCompanies({
    String search = '',
    bool refresh = false,
  }) async {
    final isNewSearch = search != _search;
    final restart = refresh || isNewSearch || _companies.items.isEmpty;
    if (!restart && (_isRestarting || _companies.isLastPage)) return _companies;

    final requestId = ++_requestId;
    final page = restart ? 1 : _companies.page + 1;
    _search = search;
    if (restart) _isRestarting = true;

    // Waits for a pause in typing, so each keystroke is not a request.
    if (isNewSearch) {
      await Future<void>.delayed(AppDurations.medium);
      if (requestId != _requestId) return _companies;
    }

    try {
      final result = await asyncHandler(
        () => ref
            .read(promotionRepositoryProvider)
            .getActiveCompanies(
              page: page,
              pageSize: AppConstants.paginationLimit,
              search: search,
            ),
      );
      if (requestId != _requestId) return _companies;
      _isRestarting = false;
      _companies = PaginationState<CompanyModel>(
        items: [if (!restart) ..._companies.items, ...result.data],
        page: page,
        pageSize: AppConstants.paginationLimit,
        total: result.total,
      );
    } on ApiException {
      if (requestId != _requestId) return _companies;
      _isRestarting = false;
      _companies = restart
          ? const PaginationState<CompanyModel>(hasError: true)
          : _companies.copyWith(hasLoadMoreError: true);
    }
    return _companies;
  }

  /// Uploads the [banner], if any, and creates the ad. Returns whether it was published;
  /// on failure [state] has the error.
  Future<bool> publish(PromotionRequest request, XFile? banner) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => asyncHandler(() => _publish(request, banner)),
    );
    if (state.hasError) return false;
    ref.invalidate(promotionControllerProvider);
    ref.invalidate(companyAdRunsProvider(request.companyId));
    return true;
  }

  Future<void> _publish(PromotionRequest request, XFile? banner) async {
    final repository = ref.read(promotionRepositoryProvider);
    final userId = ref.read(supabaseClientProvider).auth.currentUser?.id;
    if (userId == null) {
      throw ApiException('Your session has expired. Please sign in again.');
    }
    // Checked before uploading; the database enforces it too.
    final runs = await repository.getUnexpiredRuns(request.companyId);
    if (runs.overlaps(request.startDate, request.endDate)) {
      throw ApiException(
        'Another advertisement of this company already runs on some of these '
        'dates.',
      );
    }

    if (banner == null) return repository.create(request);

    final storage = ref.read(fileStorageServiceProvider);
    final bannerUrl = await storage.uploadSingleFile(
      FileUploadRequest.fromXFile(
        bucket: StorageBuckets.promotions,
        path: userId.timestampedPath(banner),
        xFile: banner,
        contentType: banner.resolvedMimeType,
      ),
    );

    try {
      await repository.create(request, bannerUrl: bannerUrl);
    } catch (_) {
      await _discard(storage, bannerUrl);
      rethrow;
    }
  }

  /// A failure only leaves an unused file, so the save error stands.
  Future<void> _discard(FileStorageService storage, String url) async {
    try {
      await storage.deleteFileFromUrl(url);
    } catch (e) {
      AppLogger.w('Unused banner not deleted: $url', error: e);
    }
  }
}
