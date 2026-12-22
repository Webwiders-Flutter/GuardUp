import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/providers/supabase/supabase.provider.dart';
import '/shared/states/pagination.state.dart';
import '../data/models/withdrawal_filters.model.dart';
import '../data/models/withdrawal_request.model.dart';
import '../data/repositories/withdrawal.repository.dart';
import '../presentation/controllers/withdrawal.controller.dart';

final withdrawalRepositoryProvider = Provider<WithdrawalRepository>((ref) {
  return WithdrawalRepository(ref.watch(supabaseClientProvider));
});

/// Admin listing of withdrawal requests for one status tab (null for all).
final withdrawalControllerProvider =
    AsyncNotifierProvider.family<
      WithdrawalController,
      PaginationState<WithdrawalRequest>,
      WithdrawalListKey
    >(WithdrawalController.new);
