import 'dart:async';

import '/core/utils/callback/async_callback.handler.dart';
import '/features/users/data/models/user_model.dart';
import '/features/auth/data/repositories/admin_user.repository.dart';
import '/features/auth/di/auth.providers.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/api/json_keys.dart';
import '/core/logger/app_logger.dart';
import '/features/auth/data/repositories/auth.repository.dart';

class AdminUserController extends AsyncNotifier<UserModel?> {
  AdminUserRepository get _repo => ref.read(adminUserRepositoryProvider);
  AuthRepository get _authRepo => ref.read(authRepositoryProvider);

  @override
  FutureOr<UserModel?> build() {
    // Rebuilds (and resubscribes) when another admin signs in.
    final userId = ref.watch(
      authControllerProvider.select((auth) => auth.value?.id),
    );
    if (userId == null) return null;

    final subscription = _repo
        .watchProfile(userId)
        .listen(
          _onProfileChanged,
          onError: (Object error) => AppLogger.w(
            'Profile realtime error: $error',
            tag: 'AdminUserController',
          ),
        );
    ref.onDispose(subscription.cancel);

    return asyncHandler(() => _repo.getProfile());
  }

  /// Applies a changed row, or fetches the profile after a (re)connect. Neither
  /// shows a loading state, and a failed fetch keeps the current profile.
  Future<void> _onProfileChanged(UserModel? changed) async {
    if (changed != null) {
      state = AsyncData(changed);
      return;
    }

    final result = await AsyncValue.guard(
      () => asyncHandler(() => _repo.getProfile()),
    );
    if (ref.mounted && result.hasValue) state = result;
  }

  /// `true` when the last [updateProfile] asked Supabase Auth to change the
  /// login email and it still waits for the confirmation link.
  bool emailChangePending = false;

  /// Saves the name and phone, and changes the login email when it differs.
  ///
  /// The email lives in Supabase Auth: `public.users.email` follows it through
  /// a database trigger, so it is never written here.
  Future<void> updateProfile({
    required String fullName,
    required String email,
    required String mobileNumber,
  }) async {
    emailChangePending = false;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      () => asyncHandler(() async {
        final currentEmail = _authRepo.currentUser?.email;
        if (email.isNotEmpty &&
            email.toLowerCase() != currentEmail?.toLowerCase()) {
          final response = await _authRepo.updateUser(
            email: email,
            // Back to this panel, not the project's default Site URL.
            emailRedirectTo: kIsWeb ? Uri.base.origin : null,
          );
          emailChangePending = response.user?.newEmail != null;
        }

        return await _repo.updateProfile(<String, dynamic>{
          JsonKeys.fullName: fullName,
          JsonKeys.mobileNumber: mobileNumber,
        });
      }),
    );

    state = result;
  }

  Future<void> refreshProfile() async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(
      () => asyncHandler(() => _repo.getProfile()),
    );
    state = result;
  }
}
