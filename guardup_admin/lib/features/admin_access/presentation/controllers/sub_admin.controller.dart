import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_constants.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/core/utils/helpers/pagination.helper.dart';
import '/shared/states/pagination.state.dart';
import '../../data/models/sub_admin.model.dart';
import '../../data/repositories/sub_admin.repository.dart';
import '../../di/admin_access.providers.dart';

class SubAdminController extends AsyncNotifier<PaginationState<SubAdmin>> {
  SubAdminRepository get _repository => ref.read(subAdminRepositoryProvider);

  String? _currentSearch;

  @override
  FutureOr<PaginationState<SubAdmin>> build() => asyncHandler(() => _load());

  Future<PaginationState<SubAdmin>> _load({
    int page = 1,
    int pageSize = AppConstants.paginationLimit,
    List<SubAdmin> previous = const [],
  }) async {
    final result = await _repository.getSubAdmins(
      page: page,
      pageSize: pageSize,
      search: _currentSearch,
    );
    return PaginationState<SubAdmin>(
      items: [...previous, ...result.data],
      page: page,
      pageSize: pageSize,
      total: result.total,
    );
  }

  Future<void> getPaginatedRecords({
    bool forceRefresh = false,
    String? search,
    int page = 1,
    int pageSize = AppConstants.paginationLimit,
  }) async {
    if (search != null) _currentSearch = search;

    final current = state.value;
    if (!forceRefresh && current != null) {
      final hasDataForPage = PaginationHelper.hasCachedPage(
        page: page,
        pageSize: pageSize,
        totalCount: current.total,
        totalItems: current.items.length,
      );
      if (hasDataForPage) {
        state = AsyncData(current.copyWith(page: page, pageSize: pageSize));
        return;
      }
    }

    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      () => asyncHandler(
        () => _load(
          page: page,
          pageSize: pageSize,
          previous: page > 1 && current != null ? current.items : const [],
        ),
      ),
    );

    state = result.hasError && current != null
        ? AsyncData(current.copyWith(hasError: true))
        : result;
  }

  /// `false` when the last change succeeded but the email to the sub-admin
  /// could not be sent.
  bool lastEmailSent = true;

  Future<void> createRecord(SubAdminCreateRequest request) =>
      _change(() => _repository.create(request));

  Future<void> updateRecord(SubAdminUpdateRequest request) =>
      _change(() => _repository.update(request));

  Future<void> deactivate(String userId) =>
      _change(() => _repository.deactivate(userId));

  Future<void> reactivate(String userId) =>
      _change(() => _repository.reactivate(userId));

  Future<void> deleteRecord(String userId) =>
      _change(() => _repository.remove(userId));

  /// Runs a change, then reloads the first page so the list matches the server.
  Future<void> _change(Future<bool> Function() action) async {
    lastEmailSent = true;
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => asyncHandler(() async {
        lastEmailSent = await action();
        return _load();
      }),
    );
  }
}
