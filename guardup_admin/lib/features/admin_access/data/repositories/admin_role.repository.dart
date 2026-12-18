import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/error/api_exception.dart';
import '/core/repositories/base.repository.dart';
import '../models/admin_role.model.dart';

final class AdminRoleRepository extends BaseSupabaseRepository<AdminRole> {
  static const String _uniqueViolation = '23505';
  static const String _foreignKeyViolation = '23503';

  AdminRoleRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.adminRoles,
        fromJson: AdminRole.fromJson,
        entityName: 'role',
        selectColumns:
            '*, ${DatabaseTables.permissions}(${JsonKeys.resource}, ${JsonKeys.action})',
        searchFields: const [JsonKeys.name, JsonKeys.description],
        primarySortColumn: JsonKeys.name,
      );

  /// Every role with its permissions. Roles are few, so there is no paging.
  Future<List<AdminRole>> getAll() async {
    final rows = await client
        .from(tableName)
        .select(selectColumns)
        .order(JsonKeys.name);
    return rows.map(AdminRole.fromJson).toList();
  }

  /// Creates ([AdminRoleRequest.id] null) or updates a role and replaces its
  /// permissions. Returns the role id.
  Future<String> save(AdminRoleRequest request) async {
    try {
      final id = await client.rpc(
        DatabaseFunctions.saveAdminRole,
        params: request.toParams(),
      );
      return id as String;
    } on PostgrestException catch (e) {
      // Unique index on the lower-cased name.
      if (e.code == _uniqueViolation) {
        throw ApiException(
          'A role with this name already exists.',
          type: ApiErrorType.conflict,
          raw: e,
        );
      }
      rethrow;
    }
  }

  /// Fails while sub-admins still have the role.
  Future<void> deleteRole(String id) async {
    try {
      await client.rpc(
        DatabaseFunctions.deleteAdminRole,
        params: {JsonKeys.pRoleId: id},
      );
    } on PostgrestException catch (e) {
      // The database explains who still has the role ("assigned to N
      // sub-admin(s)"); the generic foreign-key message would hide it.
      if (e.code == _foreignKeyViolation) {
        throw ApiException(e.message, type: ApiErrorType.validation, raw: e);
      }
      rethrow;
    }
  }
}
