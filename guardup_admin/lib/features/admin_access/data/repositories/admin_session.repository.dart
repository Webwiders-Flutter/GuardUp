import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '../models/admin_session.model.dart';

/// Loads the signed-in admin's role and permissions.
final class AdminSessionRepository {
  const AdminSessionRepository(this._client);

  final SupabaseClient _client;

  /// Fails with a Postgres `42501` error when the account is not an active
  /// admin or sub-admin.
  Future<AdminSession> getSession() async {
    final data = await _client.rpc(DatabaseFunctions.getMyAdminSession);
    return AdminSession.fromJson(data as Map<String, dynamic>);
  }
}
