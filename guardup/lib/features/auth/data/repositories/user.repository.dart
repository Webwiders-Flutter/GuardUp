import 'dart:async';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/error/api_exception.dart';
import '/core/logger/app_logger.dart';
import '/core/repositories/base.repository.dart';
import '/core/services/file_storage/file_storage.service.dart';
import '/features/payments/data/enums/user_membership_status.enum.dart';
import '../enums/user_status.enum.dart';
import '../models/user.model.dart';
import '../models/user_account_request.model.dart';

/// Typed Supabase repository for `public.users` and its embedded role/child
/// relations (`bodyguard`, `company`, `availabilities`, `user_services`, `documents`).
class UserRepository extends BaseSupabaseRepository<UserModel> {
  final FileStorageService fileStorageService;

  UserRepository(this.fileStorageService, {required super.client})
    : super(
        tableName: DatabaseTables.users,
        fromJson: UserModel.fromJson,
        entityName: 'user',
        searchFields: const [JsonKeys.name, JsonKeys.email],
        selectColumns: _profileSelect,
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  static const String _tag = 'UserRepository';

  static const String _profileSelect =
      '''
    *,
    bodyguard:bodyguards!bodyguards_user_id_fkey(*),
    company:companies!companies_user_id_fkey(*, ${JsonKeys.activeGuards}, ${JsonKeys.confirmedBookings}),
    availabilities:user_availabilities!user_availabilities_user_id_fkey(*),
    user_services!user_services_user_id_fkey(
      id,
      service:services(id, name, description, icon_name, icon_url, is_active, display_order)
    ),
    documents:user_documents!user_documents_user_id_fkey(
      *,
      document_type:document_types(*)
    )
  ''';

  /// The user's latest paid membership that has not ended: its last day (UTC)
  /// is today or later (it starts at purchase, so a start filter would only
  /// break on device clock skew). Only
  /// [getProfile] embeds it: the filter needs the current time.
  static const String _currentMembershipSelect =
      ', ${JsonKeys.currentMembership}:${DatabaseTables.userMemberships}'
      '!user_memberships_user_id_fkey(*)';

  /// Retrieves full typed profile for [id] with embedded relations.
  Future<UserModel?> getProfile(String id) async {
    AppLogger.d('getProfile: id=$id', tag: _tag);
    final today = DateTime.now().utcYyyyMMdd;
    final row = await client
        .from(DatabaseTables.users)
        .select('$_profileSelect$_currentMembershipSelect')
        .eq(JsonKeys.id, id)
        // Embedded filters only trim the membership, never the user row.
        .eq(
          '${JsonKeys.currentMembership}.${JsonKeys.status}',
          UserMembershipStatus.paid.apiValue,
        )
        .gte('${JsonKeys.currentMembership}.${JsonKeys.endDate}', today)
        .order(
          JsonKeys.endDate,
          referencedTable: JsonKeys.currentMembership,
          ascending: false,
        )
        .limit(1, referencedTable: JsonKeys.currentMembership)
        .maybeSingle();

    if (row == null) {
      AppLogger.w('No profile found in users table for id=$id', tag: _tag);
      return null;
    }
    return UserModel.fromJson(row);
  }

  /// Streams typed [UserModel] with embedded relations in real-time.
  Stream<UserModel?> watchProfile(String userId) {
    AppLogger.d(
      'Subscribing to realtime watchProfile for userId=$userId',
      tag: _tag,
    );

    final subscriptions = <StreamSubscription<List<Map<String, dynamic>>>>[];
    // Returned as the stream; closed in onCancel.
    // ignore: close_sinks
    late final StreamController<UserModel?> controller;
    Map<String, dynamic>? accountRow;
    UserModel? lastMerged;
    var watchingRelated = false;
    var generation = 0;
    var isClosed = false;

    void logError(Object error) {
      AppLogger.w(
        'Realtime subscription error for userId=$userId: $error',
        tag: _tag,
      );
    }

    Future<void> mergeAndEmit() async {
      final current = ++generation;
      UserModel? merged;
      try {
        merged = await getProfile(userId);
      } catch (e) {
        AppLogger.w(
          'Could not re-read profile for userId=$userId: $e',
          tag: _tag,
        );
      }
      if (isClosed || current != generation) return;
      final account = accountRow;
      if (account == null) return;

      UserModel? model = merged;
      if (model == null) {
        final accountModel = UserModel.fromJson(account);
        model = lastMerged != null
            ? lastMerged!.copyWith(
                name: accountModel.name,
                email: accountModel.email,
                phoneCode: accountModel.phoneCode,
                phoneNumber: accountModel.phoneNumber,
                role: accountModel.role,
                status: accountModel.status,
                rejectionReason: accountModel.rejectionReason,
                profileImageUrl: accountModel.profileImageUrl,
                gender: accountModel.gender,
                isPushNotificationEnabled:
                    accountModel.isPushNotificationEnabled,
                metadata: accountModel.metadata,
                updatedAt: accountModel.updatedAt,
              )
            : accountModel;
      }
      lastMerged = model;
      controller.add(model);
    }

    // The users / profile / documents streams each replay a snapshot on
    // subscribe (and often change together), so coalesce bursts into a single
    // profile re-read instead of one query per event.
    Timer? mergeDebounce;
    void emitMerged() {
      mergeDebounce?.cancel();
      mergeDebounce = Timer(const Duration(milliseconds: 250), mergeAndEmit);
    }

    void watchRelatedTables(String? role) {
      if (watchingRelated) return;
      final profileTable = switch (role) {
        'GUARD' => DatabaseTables.bodyguards,
        'COMPANY' => DatabaseTables.companies,
        _ => null,
      };

      watchingRelated = true;

      if (profileTable != null) {
        subscriptions.add(
          client
              .from(profileTable)
              .stream(primaryKey: [JsonKeys.id])
              .eq(JsonKeys.userId, userId)
              .listen((_) => emitMerged(), onError: logError),
        );
      }

      subscriptions.add(
        client
            .from(DatabaseTables.userDocuments)
            .stream(primaryKey: [JsonKeys.id])
            .eq(JsonKeys.userId, userId)
            .listen((_) => emitMerged(), onError: logError),
      );
    }

    // The account row is the one that carries status changes (blocked,
    // approved, ...), so its stream must never stay dead: when the realtime
    // channel errors or closes (network drop, app in the background, socket
    // timeout) it is re-opened after a short delay. Every subscribe replays the
    // current row, so a change made while it was down is caught up.
    Timer? resubscribeTimer;
    var resubscribeAttempt = 0;
    StreamSubscription<List<Map<String, dynamic>>>? accountSubscription;

    void subscribeAccount() {
      if (isClosed) return;
      unawaited(accountSubscription?.cancel());

      void scheduleResubscribe() {
        if (isClosed) return;
        resubscribeTimer?.cancel();
        final seconds = (1 << resubscribeAttempt).clamp(1, 30);
        if (resubscribeAttempt < 5) resubscribeAttempt++;
        resubscribeTimer = Timer(Duration(seconds: seconds), subscribeAccount);
      }

      accountSubscription = client
          .from(DatabaseTables.users)
          .stream(primaryKey: [JsonKeys.id])
          .eq(JsonKeys.id, userId)
          .listen(
            (rows) {
              resubscribeAttempt = 0;
              if (rows.isEmpty) {
                AppLogger.w(
                  'Realtime stream received empty rows for userId=$userId (User might be deleted)',
                  tag: _tag,
                );
                generation++;
                accountRow = null;
                lastMerged = null;
                controller.add(null);
                return;
              }
              final row = rows.first;
              accountRow = row;
              watchRelatedTables(row[JsonKeys.role] as String?);
              emitMerged();
            },
            onError: (Object error) {
              logError(error);
              scheduleResubscribe();
            },
            onDone: scheduleResubscribe,
          );
    }

    controller = StreamController<UserModel?>(
      onListen: subscribeAccount,
      onCancel: () async {
        isClosed = true;
        mergeDebounce?.cancel();
        resubscribeTimer?.cancel();
        await accountSubscription?.cancel();
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        subscriptions.clear();
      },
    );

    return controller.stream;
  }

  /// Updates account-level fields on `public.users`.
  Future<UserModel> updateAccount(String id, UserAccountRequest request) async {
    AppLogger.d('updateAccount: id=$id', tag: _tag);
    final payload = request.toJson();
    if (payload.isNotEmpty) {
      await client
          .from(DatabaseTables.users)
          .update(payload)
          .eq(JsonKeys.id, id);
    }
    final updated = await getProfile(id);
    if (updated == null) {
      throw ApiException('User profile not found after update.');
    }
    return updated;
  }

  /// Sends a rejected account back to admin review (`PENDING_APPROVAL`).
  ///
  /// Does nothing for an `INCOMPLETE` one: that is submitted by its registration
  /// fee (see [isSubmittedForReview]) or by [submitFreeRegistration].
  Future<void> submitForReview(String userId) async {
    await client
        .from(DatabaseTables.users)
        .update({
          JsonKeys.status: UserStatus.pendingApproval.apiValue,
          JsonKeys.updatedAt: DateTime.now().toIso8601String(),
        })
        .eq(JsonKeys.id, userId)
        .eq(JsonKeys.status, UserStatus.rejected.apiValue);
  }

  /// Submits the signed-in guard / company for review without a payment. The
  /// database refuses it while there is a registration fee.
  Future<void> submitFreeRegistration() async {
    await client.rpc(DatabaseFunctions.submitFreeRegistration);
  }

  /// Whether the account is past onboarding: the payment webhook moves it on
  /// once the registration fee is paid.
  Future<bool> isSubmittedForReview(String userId) async {
    final row = await client
        .from(DatabaseTables.users)
        .select(JsonKeys.id)
        .eq(JsonKeys.id, userId)
        .neq(JsonKeys.status, UserStatus.incomplete.apiValue)
        .maybeSingle();
    return row != null;
  }

  /// Checks whether an active (non-deleted) account already owns [email] or [phone].
  ///
  /// Swallows RPC errors so a failed pre-check never blocks sign-up (PARITY).
  Future<String?> checkRegistrationConflict({
    required String email,
    String? phone,
    String? phoneCode,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    final cleanPhone = phone?.trim();
    final cleanPhoneCode = phoneCode?.trim() ?? '+91';

    AppLogger.d('checkRegistrationConflict: $cleanEmail', tag: _tag);

    try {
      final res = await client.rpc(
        DatabaseFunctions.checkRegistrationConflict,
        params: {
          JsonKeys.pEmail: cleanEmail,
          JsonKeys.pPhoneNumber: cleanPhone,
          JsonKeys.pPhoneCode: cleanPhoneCode,
        },
      );

      if (res is Map) {
        final hasConflict = res['has_conflict'] == true;
        if (hasConflict) {
          final message =
              res['message'] as String? ??
              'This account is already registered. Please sign in or use different details.';
          AppLogger.w('Conflict detected: $message', tag: _tag);
          return message;
        }
      }

      AppLogger.d('checkRegistrationConflict: No active conflicts', tag: _tag);
      return null;
    } catch (e) {
      AppLogger.w('checkRegistrationConflict error: $e', tag: _tag);
      return null;
    }
  }

  /// Checks whether an account with [email] exists for password reset.
  Future<({bool exists, String? errorMessage})> checkEmailExists(
    String email,
  ) async {
    final cleanEmail = email.trim().toLowerCase();
    AppLogger.d('checkEmailExists: $cleanEmail', tag: _tag);

    try {
      final conflictRes = await client.rpc(
        DatabaseFunctions.checkRegistrationConflict,
        params: {
          JsonKeys.pEmail: cleanEmail,
          JsonKeys.pPhoneNumber: null,
          JsonKeys.pPhoneCode: null,
        },
      );

      if (conflictRes is Map) {
        final hasConflict = conflictRes['has_conflict'] == true;
        if (!hasConflict) {
          return (
            exists: false,
            errorMessage: 'No account found with this email. Please check your email or sign up.',
          );
        }
        return (exists: true, errorMessage: null);
      }

      return (exists: true, errorMessage: null);
    } catch (e) {
      AppLogger.w('checkEmailExists error: $e', tag: _tag);
      return (exists: true, errorMessage: null);
    }
  }
}
