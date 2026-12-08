import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '../models/create_user_report_request.model.dart';

/// Repository for `public.user_reports`. The app can only submit: reports are
/// readable by admins alone.
class UserReportRepository {
  const UserReportRepository(this._client);

  final SupabaseClient _client;

  Future<void> submit(CreateUserReportRequest request) async {
    await _client.from(DatabaseTables.userReports).insert(request.toJson());
  }
}
