import '/core/providers/supabase/supabase.provider.dart';
import '/features/users/data/enums/user_role.enum.dart';
import '/features/users/data/enums/user_status.enum.dart';
import '/features/users/data/models/review.model.dart';
import '/features/users/data/models/review_filters.model.dart';
import '/features/users/data/models/user_model.dart';
import '/features/users/data/models/user_membership.model.dart';
import '/features/users/data/repositories/review.repository.dart';
import '/features/users/data/repositories/user_membership.repository.dart';
import '/features/users/data/repositories/user_review.repository.dart';
import '/features/users/data/repositories/users.repository.dart';
import '/features/users/presentation/controllers/user_review.controller.dart';
import '/features/users/presentation/controllers/user_reviews.controller.dart';
import '/features/users/presentation/controllers/users.controller.dart';
import '/shared/states/pagination.state.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef UsersListKey = ({
  UserRoleType role,
  UserStatus? status,
  bool featuredOnly,
  bool expiredRequestsOnly,
});

final usersRepositoryProvider = Provider<UsersRepository>((ref) {
  return UsersRepository(ref.watch(supabaseClientProvider));
});
final usersControllerProvider =
    AsyncNotifierProvider.family<
      UsersController,
      PaginationState<UserModel>,
      UsersListKey
    >(UsersController.new);

/// Fetches a single user's detailed profile by their [userId].
final userDetailsProvider = FutureProvider.autoDispose
    .family<UserModel, String>((ref, userId) async {
      final repository = ref.read(usersRepositoryProvider);
      return repository.getDetails(userId);
    });

final userReviewRepositoryProvider = Provider<UserReviewRepository>((ref) {
  return UserReviewRepository(ref.watch(supabaseClientProvider));
});

/// Application review actions (approve / reject documents and profile) for
/// the user with the given id.
final userReviewControllerProvider = AsyncNotifierProvider.autoDispose
    .family<UserReviewController, void, String>(UserReviewController.new);

final userMembershipRepositoryProvider = Provider<UserMembershipRepository>((
  ref,
) {
  return UserMembershipRepository(ref.watch(supabaseClientProvider));
});

/// The membership a user currently has, or `null` if they have none.
final userCurrentMembershipProvider = FutureProvider.autoDispose
    .family<UserMembershipModel?, String>((ref, userId) {
      return ref.read(userMembershipRepositoryProvider).getCurrent(userId);
    });

final reviewRepositoryProvider = Provider<ReviewRepository>((ref) {
  return ReviewRepository(ref.watch(supabaseClientProvider));
});

/// Paginated reviews for a company, bodyguard, or customer.
final userReviewsControllerProvider = AsyncNotifierProvider.autoDispose
    .family<
      UserReviewsController,
      PaginationState<ReviewModel>,
      UserReviewsKey
    >(UserReviewsController.new);
