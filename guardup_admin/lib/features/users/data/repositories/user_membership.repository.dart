import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/extensions/datetime.extension.dart';
import '/features/users/data/enums/user_membership_status.enum.dart';
import '/features/users/data/models/user_membership.model.dart';

/// Reads the memberships a user bought (admins read all rows through the
/// "Admins have full access to user memberships" RLS policy).
final class UserMembershipRepository {
  const UserMembershipRepository(this._client);

  final SupabaseClient _client;

  /// The membership that is active right now (started, not yet ended), or
  /// `null`. If several overlap, the one that ends last wins.
  Future<UserMembershipModel?> getCurrent(String userId) async {
    final today = DateTime.now().utcYyyyMMdd;
    final response = await _client
        .from(DatabaseTables.userMemberships)
        .select()
        .eq(JsonKeys.userId, userId)
        .eq(JsonKeys.status, UserMembershipStatus.paid.apiValue)
        .lte(JsonKeys.startDate, today)
        .gte(JsonKeys.endDate, today)
        .order(JsonKeys.endDate, ascending: false)
        .limit(1)
        .maybeSingle();

    return response == null ? null : UserMembershipModel.fromJson(response);
  }
}
