import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/api_endpoints.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/error/api_exception.dart';
import '/core/repositories/base.repository.dart';
import '/features/users/data/enums/user_role.enum.dart';
import '/features/users/data/enums/user_status.enum.dart';
import '../models/sub_admin.model.dart';

/// Actions of the manage-subadmin Edge Function.
enum _SubAdminAction {
  create('create'),
  update('update'),
  deactivate('deactivate'),
  reactivate('reactivate'),
  delete('delete');

  const _SubAdminAction(this.apiValue);
  final String apiValue;
}

/// Sub-admin accounts. Reads go to `public.users`; every change goes through the
/// manage-subadmin Edge Function, which creates the login and checks that the
/// caller is the super admin.
final class SubAdminRepository extends BaseSupabaseRepository<SubAdmin> {
  SubAdminRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.users,
        fromJson: SubAdmin.fromJson,
        entityName: 'sub-admin',
        selectColumns:
            '${JsonKeys.id}, ${JsonKeys.name}, ${JsonKeys.email}, '
            '${JsonKeys.phoneCode}, ${JsonKeys.mobileNumber}, '
            '${JsonKeys.status}, ${JsonKeys.adminRoleId}, ${JsonKeys.createdAt}, '
            '${DatabaseTables.adminRoles}(${JsonKeys.id}, ${JsonKeys.name})',
        searchFields: const [JsonKeys.name, JsonKeys.email],
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  /// Live sub-admins (deleted accounts are hidden).
  Future<({List<SubAdmin> data, int total})> getSubAdmins({
    required int page,
    required int pageSize,
    String? search,
  }) {
    return fetchPaginated(
      page: page,
      pageSize: pageSize,
      search: search,
      customQuery: (query) => query
          .eq(JsonKeys.role, UserRoleType.subadmin.apiValue)
          .neq(JsonKeys.status, UserStatus.deleted.apiValue),
    );
  }

  /// The change methods return whether the email to the sub-admin went out
  /// (`false` only when the function tried to send one and failed).
  Future<bool> create(SubAdminCreateRequest request) =>
      _invoke(_SubAdminAction.create, request.toJson());

  Future<bool> update(SubAdminUpdateRequest request) =>
      _invoke(_SubAdminAction.update, request.toJson());

  /// Blocks the account and its login.
  Future<bool> deactivate(String userId) =>
      _invoke(_SubAdminAction.deactivate, {JsonKeys.userId: userId});

  Future<bool> reactivate(String userId) =>
      _invoke(_SubAdminAction.reactivate, {JsonKeys.userId: userId});

  /// Removes the login; the row stays as DELETED.
  Future<bool> remove(String userId) =>
      _invoke(_SubAdminAction.delete, {JsonKeys.userId: userId});

  Future<bool> _invoke(
    _SubAdminAction action,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await client.functions.invoke(
        ApiEndpoints.manageSubAdmin,
        body: {JsonKeys.action: action.apiValue, ...body},
      );
      final data = response.data;
      return !(data is Map && data[JsonKeys.emailSent] == false);
    } on FunctionException catch (e) {
      // The function answers errors as { "success": false, "error": "<text>" }.
      final details = e.details;
      final message = details is Map && details['error'] is String
          ? details['error'] as String
          : 'Could not complete the request. Please try again.';
      throw ApiException(
        message,
        statusCode: e.status,
        type: switch (e.status) {
          401 => ApiErrorType.unauthorized,
          403 => ApiErrorType.forbidden,
          404 => ApiErrorType.notFound,
          409 => ApiErrorType.conflict,
          >= 500 => ApiErrorType.server,
          _ => ApiErrorType.validation,
        },
        raw: e,
      );
    }
  }
}
