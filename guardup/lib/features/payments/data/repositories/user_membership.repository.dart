import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_functions.dart';
import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '../models/membership_upgrade_quote.model.dart';
import '../models/user_membership.model.dart';

/// `public.user_memberships`: memberships the signed-in user bought. Rows are
/// created by the `stripe-webhook` edge function, never by the app.
class UserMembershipRepository {
  const UserMembershipRepository(this._client);

  final SupabaseClient _client;

  /// The membership bought with the Stripe payment [paymentIntentId], or
  /// `null` if the webhook has not created it yet.
  Future<UserMembershipModel?> getByPaymentIntent(
    String paymentIntentId,
  ) async {
    final row = await _client
        .from(DatabaseTables.userMemberships)
        .select()
        .eq(JsonKeys.paymentIntentId, paymentIntentId)
        .maybeSingle();
    return row == null ? null : UserMembershipModel.fromJson(row);
  }

  /// What upgrading to each plan that costs more than the current one would
  /// cost. Empty without a current membership.
  Future<List<MembershipUpgradeQuote>> getUpgradeQuotes() async {
    final rows = await _client.rpc(
      DatabaseFunctions.getMembershipUpgradeQuotes,
    );
    return (rows as List<dynamic>)
        .map((r) => MembershipUpgradeQuote.fromJson(r as Map<String, dynamic>))
        .toList();
  }
}
