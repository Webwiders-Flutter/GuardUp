import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/auth/bloc/auth_bloc.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/misc/user_avatar.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../bloc/blocked_users/blocked_users_cubit.dart';
import '../../data/models/blocked_user.model.dart';

/// The accounts the signed-in user has blocked, each with an Unblock button.
/// Reached from the profile, for every role.
class BlockedUsersScreen extends StatelessWidget {
  static const route = '/blocked-users';

  const BlockedUsersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final userId = context.read<AuthBloc>().state.user?.id ?? '';
    return BlocProvider(
      create: (_) => sl<BlockedUsersCubit>(param1: userId)..load(),
      child: const BlockedUsersView(),
    );
  }
}

/// The list, driven by the [BlockedUsersCubit] above it.
class BlockedUsersView extends StatelessWidget {
  const BlockedUsersView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BlockedUsersCubit, BlockedUsersState>(
      listenWhen: (p, c) => p.action != c.action && c.action.isFailure,
      listener: (context, state) =>
          AppSnackbar.error(context.apiErrorText(state.action.errorOrNull)),
      builder: (context, state) => Scaffold(
        backgroundColor: context.colors.transparent,
        appBar: AppAppBar.transparent(
          title: context.l10n.blockedUsers,
          showBackIcon: true,
          alignTitle: AlignTitle.center,
          onBackTap: () => context.pop(),
        ),
        body: _body(context, state),
      ),
    );
  }

  Widget _body(BuildContext context, BlockedUsersState state) {
    final cubit = context.read<BlockedUsersCubit>();
    final users = state.users.dataOrNull;

    if (users == null) {
      if (!state.users.isFailure) return const AppStateView.loading();
      return AppStateView.error(
        message: context.apiErrorText(state.users.errorOrNull),
        onAction: cubit.load,
      );
    }
    if (users.isEmpty) {
      return AppStateView.empty(
        icon: Icons.block_rounded,
        message: context.l10n.noBlockedUsers,
        subtitle: context.l10n.noBlockedUsersHint,
      );
    }

    return RefreshIndicator(
      onRefresh: cubit.load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: context.horizontalEdgeInsets.add(AppSpacing.xxl.bPadding),
        itemCount: users.length,
        separatorBuilder: (_, _) => AppSpacing.md.h,
        itemBuilder: (context, index) => _BlockedUserCard(
          user: users[index],
          isUnblocking: state.unblockingIds.contains(users[index].userId),
        ),
      ),
    );
  }
}

class _BlockedUserCard extends StatelessWidget {
  const _BlockedUserCard({required this.user, required this.isUnblocking});

  final BlockedUserModel user;
  final bool isUnblocking;

  @override
  Widget build(BuildContext context) {
    final blockedAt = user.blockedAt;
    return WrapperCard(
      child: Row(
        children: [
          UserAvatar(imageUrl: user.imageUrl, size: AppSizes.avatarLg),
          AppSpacing.md.w,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name ?? context.l10n.chatUnknownName,
                  style: context.textTheme.titleSmall?.semiBold(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (blockedAt != null)
                  Text(
                    context.l10n.blockedOn(blockedAt.toLocal().ddMMMMyyyy),
                    style: context.textTheme.bodySmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          AppSpacing.md.w,
          AppButton(
            text: context.l10n.unblock,
            type: ButtonType.secondaryOff,
            size: ButtonSize.small,
            isFlexible: true,
            isLoading: isUnblocking,
            onPressed: () =>
                context.read<BlockedUsersCubit>().unblock(user.userId),
          ),
        ],
      ),
    );
  }
}
