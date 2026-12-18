import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_durations.dart';
import '/core/error/api_exception.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '/features/auth/di/auth.providers.dart';
import '../../data/models/admin_session.model.dart';
import '../../data/repositories/admin_session.repository.dart';
import '../../di/admin_access.providers.dart';

/// Loads the admin's role and permissions after sign-in.
///
/// The state is an error when the account may not use the panel (a customer, a
/// blocked sub-admin): the shell then shows the "no access" page.
class AdminSessionController extends AsyncNotifier<AdminSession?> {
  AdminSessionRepository get _repository =>
      ref.read(adminSessionRepositoryProvider);

  @override
  FutureOr<AdminSession?> build() {
    // Rebuilds (and reloads) when another admin signs in.
    final userId = ref.watch(
      authControllerProvider.select((auth) => auth.value?.id),
    );
    if (userId == null) return null;

    final timer = Timer.periodic(AppDurations.sessionRefresh, (_) => refresh());
    ref.onDispose(timer.cancel);

    return asyncHandler(() => _repository.getSession());
  }

  /// Reloads the session without a loading state, so the page stays in place.
  /// A failed reload keeps the current session, except when the account lost
  /// its access, which is shown at once.
  Future<void> refresh() async {
    final result = await AsyncValue.guard(
      () => asyncHandler(() => _repository.getSession()),
    );
    if (!ref.mounted) return;

    final error = result.error;
    final lostAccess =
        error is ApiException && error.type == ApiErrorType.forbidden;
    if (result.hasValue || state.value == null || lostAccess) {
      state = result;
    }
  }
}
