import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/utils/callback/async_callback.handler.dart';
import '../../data/models/admin_role.model.dart';
import '../../data/repositories/admin_role.repository.dart';
import '../../di/admin_access.providers.dart';

/// The admin roles with their permissions (super admin screens).
class AdminRoleController extends AsyncNotifier<List<AdminRole>> {
  AdminRoleRepository get _repository => ref.read(adminRoleRepositoryProvider);

  @override
  FutureOr<List<AdminRole>> build() => asyncHandler(() => _repository.getAll());

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => asyncHandler(() => _repository.getAll()),
    );
  }

  /// Creates or updates a role, then reloads the list.
  Future<void> save(AdminRoleRequest request) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => asyncHandler(() async {
        await _repository.save(request);
        return _repository.getAll();
      }),
    );
  }

  Future<void> delete(String id) async {
    final current = state.value;
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => asyncHandler(() async {
        await _repository.deleteRole(id);
        return [
          for (final role in current ?? const <AdminRole>[])
            if (role.id != id) role,
        ];
      }),
    );
  }
}
