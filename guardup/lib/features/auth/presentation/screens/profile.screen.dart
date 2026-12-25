import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/features/company/company.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/auth/bloc/account/account_bloc.dart';
import '/features/auth/bloc/auth_bloc.dart';
import '/features/auth/bloc/auth_event.dart';
import '/features/auth/bloc/auth_state.dart';
import '/features/blocking/blocking.dart';
import '/features/rating_and_reviews/rating_and_reviews.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/feedbacks/widgets/app_file_preview.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '/features/payments/presentation/screens/membership_plans.screen.dart';
import '/features/promotions/promotions.dart';
import '../../data/enums/user_role.enum.dart';
import '/features/auth/presentation/screens/account_status.screen.dart';
import '/features/body_guard/presentation/screens/body_guard_profile.screen.dart';
import '/features/auth/presentation/screens/change_password.screen.dart';
import '/features/legal/presentation/screens/contact_us.screen.dart';
import '/features/auth/presentation/screens/edit_profile.screen.dart';
import '/features/legal/presentation/screens/legal_content.screen.dart';
import '/features/auth/presentation/screens/login.screen.dart';
import '/features/payments/presentation/screens/my_bank_details.screen.dart';
import '/features/payments/presentation/screens/my_wallet.screen.dart';
import '/features/payments/presentation/screens/withdrawal_history.screen.dart';
import '/features/customer/presentation/screens/my_guards.screen.dart';

class ProfileScreen extends StatelessWidget {
  static const route = '/profile';

  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<AccountBloc>(),
      child: BlocListener<AccountBloc, AccountState>(
        listenWhen: (prev, curr) => prev.status != curr.status,
        listener: (context, accountState) {
          if (accountState.status.isSuccess &&
              accountState.status.dataOrNull == AccountAction.accountDeleted) {
            context.go(AccountStatusScreen.deletedRoute);
          } else if (accountState.status.isFailure) {
            AppSnackbar.error(
              context.apiErrorText(
                accountState.status.errorOrNull,
                fallback: context.l10n.failedToDeleteAccountPleaseTry,
              ),
            );
          }
        },
        child: BlocBuilder<AuthBloc, AuthState>(
          builder: (context, state) {
            final role = state.sessionRole;

            return Scaffold(
              appBar: AppAppBar.transparent(
                title: role.profileTitle(context.l10n),
                fontSize: 16,
                showBackIcon: false,
                alignTitle: .left,
                showNotificationIcon: true,
              ),
              body: SingleChildScrollView(
                padding: context.horizontalEdgeInsets,
                child: Column(
                  children: [
                    // 1. Dynamic Profile Header Card
                    if (role == UserRole.company)
                      _buildCompanyCard(context, state)
                    else if (role == UserRole.guard)
                      _buildGuardCard(context, state)
                    else
                      _buildCustomerCard(context, state),
                    AppSpacing.xl.h,

                    // 2. Edit Profile Menu Card
                    // if (role != UserRole.guard)
                    _ProfileMenuCard(
                      title: context.l10n.editProfile,
                      icon: Icons.person_outline_rounded,
                      onTap: () {
                        context.push(EditProfileScreen.route);
                        // switch (role) {
                        //   case UserRole.customer:
                        //     context.push(EditProfileScreen.route);
                        //     break;
                        //   case UserRole.company:
                        //     context.push(EditProfileScreen.route);
                        //     break;
                        //   default:
                        // }
                      },
                    ),
                    // 4. Common Settings Menu Cards
                    _ProfileMenuCard(
                      title: context.l10n.changePassword,
                      icon: Icons.lock_outline_rounded,
                      onTap: () {
                        context.push(ChangePasswordScreen.route);
                      },
                    ),
                    // 3. Role-Specific Menu Cards
                    if (role == UserRole.customer) ...[
                      _ProfileMenuCard(
                        title: context.l10n.transactionHistory.toUpperCase(),
                        icon: Icons.receipt_long_outlined,
                        onTap: () {
                          context.push(MyWalletScreen.route);
                        },
                      ),
                      _ProfileMenuCard(
                        title: context.l10n.myGuards.toUpperCase(),
                        icon: Icons.favorite_border_rounded,
                        onTap: () => context.push(MyGuardsScreen.route),
                      ),
                      _ProfileMenuCard(
                        title: context.l10n.membershipPlanTitleCase
                            .toUpperCase(),
                        icon: Icons.card_membership_outlined,
                        onTap: () {
                          context.push(
                            MembershipPlansScreen.route,
                            extra: MembershipPlanArgs(
                              mode: MembershipPlanMode.profile,
                              activeMembership: state.activeMembership,
                            ),
                          );
                        },
                      ),
                    ] else if (role == UserRole.guard) ...[
                      _ProfileMenuCard(
                        title: context.l10n.personalInformation.toUpperCase(),
                        icon: Icons.person,
                        onTap: () {
                          context.push(BodyGuardProfileScreen.route);
                        },
                      ),
                      _ProfileMenuCard(
                        title: context.l10n.myWallet,
                        icon: Icons.account_balance_wallet_outlined,
                        onTap: () {
                          context.push(MyWalletScreen.route);
                        },
                      ),
                      _ProfileMenuCard(
                        title: context.l10n.myBankDetails,
                        icon: Icons.account_balance_outlined,
                        onTap: () {
                          context.push(MyBankDetailsScreen.route);
                        },
                      ),
                      _ProfileMenuCard(
                        title: context.l10n.withdrawalHistory.toUpperCase(),
                        icon: Icons.history_rounded,
                        onTap: () {
                          context.push(WithdrawalHistoryScreen.route);
                        },
                      ),
                      _ProfileMenuCard(
                        title: context.l10n.reviewAndRatings,
                        icon: Icons.star_outline_rounded,
                        onTap: () {
                          context.push(BodyGuardProfileScreen.route);
                        },
                      ),
                    ] else if (role == UserRole.company) ...[
                      _ProfileMenuCard(
                        title: context.l10n.companyInformation.toUpperCase(),
                        icon: Icons.person_outline_rounded,
                        onTap: () {
                          context.push(CompanyInformationScreen.route);
                        },
                      ),
                      _ProfileMenuCard(
                        title: context.l10n.myWallet,
                        icon: Icons.account_balance_wallet_outlined,
                        onTap: () {
                          context.push(MyWalletScreen.route);
                        },
                      ),
                      _ProfileMenuCard(
                        title: context.l10n.myBank,
                        icon: Icons.account_balance_outlined,
                        onTap: () {
                          context.push(MyBankDetailsScreen.route);
                        },
                      ),
                      _ProfileMenuCard(
                        title: context.l10n.withdrawalHistory.toUpperCase(),
                        icon: Icons.history_rounded,
                        onTap: () {
                          context.push(WithdrawalHistoryScreen.route);
                        },
                      ),
                      _ProfileMenuCard(
                        title: context.l10n.businessDocuments,
                        icon: Icons.folder_shared_outlined,
                        onTap: () {
                          context.push(CompanyDocumentsScreen.route);
                        },
                      ),
                      CompanyAdsGate(
                        child: _ProfileMenuCard(
                          title: context.l10n.promoteYourCompany.toUpperCase(),
                          icon: Icons.campaign_outlined,
                          onTap: () => context.push(PromotionsScreen.route),
                        ),
                      ),
                    ],

                    // _ProfileMenuCard(
                    //   title: context.l10n.notifications.toUpperCase(),
                    //   icon: Icons.notifications_none_rounded,
                    //   onTap: () {
                    //     context.push(NotificationsScreen.route);
                    //   },
                    // ),
                    _ProfileMenuCard(
                      title: context.l10n.blockedUsers.toUpperCase(),
                      icon: Icons.block_rounded,
                      onTap: () => context.push(BlockedUsersScreen.route),
                    ),
                    _ProfileMenuCard(
                      title: context.l10n.privacyPolicy,
                      icon: Icons.privacy_tip_outlined,
                      onTap: () {
                        context.push(
                          LegalContentScreen.privacyPolicyRoute,
                          extra: role,
                        );
                      },
                    ),
                    _ProfileMenuCard(
                      title: context.l10n.termsAndConditions,
                      icon: Icons.gavel_outlined,
                      onTap: () {
                        context.push(
                          LegalContentScreen.termsRoute,
                          extra: role,
                        );
                      },
                    ),
                    _ProfileMenuCard(
                      title: context.l10n.contactUs.toUpperCase(),
                      icon: Icons.support_agent_outlined,
                      onTap: () {
                        context.push(ContactUsScreen.route);
                      },
                    ),
                    _ProfileMenuCard(
                      title: context.l10n.logOut.toUpperCase(),
                      textColor: context.colors.error,
                      icon: Icons.logout_rounded,
                      onTap: () async {
                        final result = await AppPopup.showLogoutConfirmation(
                          context,
                        );
                        if (result?.action == PopupAction.confirm &&
                            context.mounted) {
                          context.read<AuthBloc>().add(
                            const AuthSignOutRequested(),
                          );
                          context.go(LoginScreen.route);
                        }
                      },
                    ),
                    _ProfileMenuCard(
                      title: context.l10n.deleteAccount,
                      textColor: context.colors.error,
                      icon: Icons.delete_forever_rounded,
                      onTap: () async {
                        final result =
                            await AppPopup.showDeleteAccountConfirmation(
                              context,
                            );
                        if (result?.action == PopupAction.confirm &&
                            context.mounted) {
                          context.read<AccountBloc>().add(
                            const AccountDeleteRequested(),
                          );
                        }
                      },
                    ),
                    AppSpacing.xxl.h,
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCompanyCard(BuildContext context, AuthState state) {
    final company = state.user?.company;
    final companyName =
        company?.displayName ??
        state.user?.name ??
        context.l10n.securityCompany;
    final logoUrl = state.user?.profileImageUrl;

    final dynamicCompany = CompanyModel(
      id: company?.id ?? state.user?.id ?? '',
      companyName: companyName,
      experienceYears: company?.experienceYears ?? 0,
      activeGuards: context.select<AuthBloc, int>(
        (bloc) => bloc.state.user?.company?.activeGuards ?? 0,
      ),
    );

    return CompanyCard(
      company: dynamicCompany,
      onTap: () => context.push(CompanyInformationScreen.route),
      onAvatarTap: () {
        final imagePath = logoUrl ?? Assets.images.appLogo.path;
        AppFilePreviewSheet.openInViewer(
          context,
          title: companyName,
          fileUrl: imagePath,
        );
      },
    );
  }

  Widget _buildGuardCard(BuildContext context, AuthState state) {
    final guard = state.user?.bodyguard;
    final guardName = (guard?.name.isNotEmpty == true)
        ? guard!.name
        : (state.user?.name.isNotEmpty == true
              ? state.user!.name
              : context.l10n.operativeGuard);
    final hourlyRate = (guard?.hourlyRate ?? 0) > 0 ? guard!.hourlyRate : 45.0;
    final rating = guard?.rating ?? 0.0;
    final avatar = (guard?.profileImageUrl?.isNotEmpty == true)
        ? guard!.profileImageUrl!
        : ((state.user?.profileImageUrl?.isNotEmpty == true)
              ? state.user!.profileImageUrl!
              : Assets.images.dummyAvatar.path);

    final specialization = (guard?.bio.isNotEmpty == true)
        ? guard!.bio
        : (state.userServices.isNotEmpty
              ? state.userServices.map((s) => s.name).join(', ')
              : context.l10n.executiveVipProtection);
    final location = (guard?.address?.isNotEmpty == true)
        ? guard!.address!
        : context.l10n.locationNotSet;

    return _ProfileCard(
      name: guardName,
      specialization: specialization,
      rating: rating,
      location: location,
      hourlyRate: hourlyRate,
      avatarAssetPath: avatar,
      isVerified: true,
      onTap: () => context.push(BodyGuardProfileScreen.route),
    );
  }

  Widget _buildCustomerCard(BuildContext context, AuthState state) {
    final customerName = state.user?.name ?? '';
    final email = state.user?.email ?? '';
    final avatar = (state.user?.profileImageUrl?.isNotEmpty == true)
        ? state.user!.profileImageUrl!
        : Assets.images.dummyAvatar.path;

    return _ProfileCard(
      name: customerName.isNotEmpty ? customerName : '',
      specialization: email.isNotEmpty ? email : '',
      rating: 0.0,
      location: '',
      hourlyRate: 0,
      avatarAssetPath: avatar,
      isVerified: true,
      showRating: false,
      onTap: () => context.push(EditProfileScreen.route),
    );
  }
}

/// Private stateless widget for the primary profile information card.
class _ProfileCard extends StatelessWidget {
  final String name;
  final String specialization;
  final double rating;
  final String location;
  final num hourlyRate;
  final String avatarAssetPath;
  final bool isVerified;
  final bool showRating;
  final VoidCallback? onTap;

  const _ProfileCard({
    required this.name,
    required this.specialization,
    required this.rating,
    required this.location,
    required this.hourlyRate,
    required this.avatarAssetPath,
    required this.onTap,
    this.isVerified = true,
    this.showRating = true,
  });

  void _openImagePreview(BuildContext context) {
    final imagePath = avatarAssetPath.isNotEmpty
        ? avatarAssetPath
        : Assets.images.dummyAvatar.path;

    AppFilePreviewSheet.openInViewer(context, title: name, fileUrl: imagePath);
  }

  @override
  Widget build(BuildContext context) {
    return WrapperCard(
      onTap: onTap,
      padding: AppSpacing.xlg.allPadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Avatar with Verified Badge
          Stack(
            clipBehavior: Clip.none,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openImagePreview(context),
                child: AppImage.auto(
                  source: avatarAssetPath.isNotEmpty
                      ? avatarAssetPath
                      : Assets.images.dummyAvatar.path,
                  width: 22.wPercent(context),
                  height: 22.wPercent(context),
                  borderRadius: AppRadius.md.toBorderRadius,
                  fit: BoxFit.cover,
                ),
              ),
              if (isVerified)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: QuickContainer(
                    shape: QuickContainerShape.circle,
                    color: context.colors.surface,
                    p: AppSpacing.xxs,
                    child: QuickContainer(
                      shape: QuickContainerShape.circle,
                      color: context.colors.primary,
                      p: 2.5,
                      child: Icon(
                        Icons.check_rounded,
                        size: AppSizes.iconTiny,
                        color: context.colors.surface,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          AppSpacing.lg.w,

          // User details (Name, specialization, rating, location)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  style: context.textTheme.titleMedium?.bold(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                AppSpacing.xxs.h,
                Text(
                  specialization,
                  style: context.textTheme.bodySmall?.semiBold().colour(
                    context.colors.primary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (showRating) ...[
                  AppSpacing.xs.h,
                  Row(
                    children: [
                      RatingStars(rating: rating, size: AppSizes.iconSm),
                      AppSpacing.sm.w,
                      Text('•', style: context.textTheme.labelSmall),
                      AppSpacing.sm.w,
                      Expanded(
                        child: Text(
                          location,
                          style: context.textTheme.labelSmall?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          AppSpacing.sm.w,

          // Right Price & Arrow
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hourlyRate > 0) ...[
                Text(
                  hourlyRate.toUsd,
                  style: context.textTheme.titleMedium?.bold().colour(
                    context.colors.primary,
                  ),
                ),
                Text(
                  context.l10n.perHourSlash,
                  style: context.textTheme.labelSmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
                AppSpacing.xs.h,
              ],
              Icon(
                Icons.chevron_right_rounded,
                size: AppSizes.iconMd,
                color: context.colors.onSurfaceVariant,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Private stateless widget for menu options under the profile card.
class _ProfileMenuCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;
  final Color? textColor;

  const _ProfileMenuCard({
    required this.title,
    required this.icon,
    required this.onTap,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: WrapperCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.lg,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: AppSizes.iconMd,
              color: textColor ?? context.colors.primary,
            ),
            AppSpacing.md.w,
            Expanded(
              child: Text(
                title,
                style: context.textTheme.bodyMedium?.semiBold().colour(
                  textColor ?? context.colors.onSurface,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: AppSizes.iconMd,
              color: context.colors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
