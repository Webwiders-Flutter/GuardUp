import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '/app/routes/auth_refresh_listenable.dart';
import '/app/routes/redirect.dart';
import '/app/screens/main_navigation.screen.dart';
import '/app/screens/not_found.screen.dart';
import '/core/di/injection_container.dart';
import '/features/blocking/blocking.dart';
import '/features/promotions/promotions.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/booking/booking.dart';
import '/features/chat/chat.dart';
import '/features/company/company.dart';
import '/features/customer/customer.dart';
import '/features/legal/legal.dart';
import '/features/notifications/notifications.dart';
import '/features/payments/payments.dart';
import '/features/settings/settings.dart';
import '/core/utils/json_converters/enum.jsonconverter.dart';

/// [GuardDetailScreen] is opened with [GuardDetailsArgs], a [BodyGuardModel]
/// preview, or a bare bodyguard id.
GuardDetailsArgs _guardDetailsArgs(GoRouterState state) {
  return switch (state.extra) {
    final GuardDetailsArgs args => args,
    final BodyGuardModel guard => GuardDetailsArgs.fromModel(guard),
    final String id => GuardDetailsArgs(bodyguardId: id),
    _ => GuardDetailsArgs(bodyguardId: state.pathParameters['id'] ?? ''),
  };
}

final class AppRouter {
  AppRouter._();

  /// Global root navigator key for modals, overlays, and dialogs.
  static final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'root');

  static AuthRefreshListenable? _refreshListenable;

  /// Listenable that notifies [GoRouter] whenever [AuthBloc] state changes.
  static AuthRefreshListenable get refreshListenable =>
      _refreshListenable ??= AuthRefreshListenable(sl<AuthBloc>());

  static final GoRouter router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: SplashScreen.route,
    refreshListenable: refreshListenable,
    errorBuilder: (context, state) => const NotFoundScreen(),
    redirect: (context, state) async => resolveRedirect(
      authState: sl<AuthBloc>().state,
      location: state.matchedLocation,
      showCompanyAd: sl<AdminSettingsCubit>().settings.showCompanyAd,
    ),

    routes: [
      GoRoute(
        path: SplashScreen.route,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: SelectRoleScreen.route,
        builder: (context, state) => const SelectRoleScreen(),
      ),
      GoRoute(
        path: CompanyCompleteProfileScreen.route,
        builder: (context, state) => const CompanyCompleteProfileScreen(),
      ),
      GoRoute(
        path: BodyGuardCompleteProfileScreen.route,
        builder: (context, state) {
          return BodyGuardCompleteProfileScreen(
            bodyguard: state.extra as BodyGuardModel?,
          );
        },
      ),
      GoRoute(
        path: BodyGuardUploadDocumentsScreen.route,
        builder: (context, state) {
          return BodyGuardUploadDocumentsScreen(
            bodyguard: state.extra as BodyGuardModel?,
          );
        },
      ),
      GoRoute(
        path: LoginScreen.route,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: SignUpScreen.route,
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: ForgotPasswordScreen.route,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: EmailVerificationScreen.route,
        builder: (context, state) {
          // Query parameters keep the screen working without `extra`
          // (deep links, process death).
          final args = state.extra as EmailVerificationArgs?;
          final email = args?.email ?? state.uri.queryParameters['email'];
          var otpType = args?.otpType ?? OtpType.email;
          final queryType = state.uri.queryParameters['type'];
          if (queryType != null) {
            otpType = OtpType.values.fromValue(queryType) ?? otpType;
          }

          return EmailVerificationScreen(
            email: email,
            role: args?.role,
            otpType: otpType,
          );
        },
      ),
      GoRoute(
        path: ResetPasswordScreen.route,
        builder: (context, state) {
          final email =
              state.extra as String? ?? state.uri.queryParameters['email'];
          return ResetPasswordScreen(email: email);
        },
      ),
      GoRoute(
        path: UploadDocumentsScreen.route,
        builder: (context, state) => const UploadDocumentsScreen(),
      ),
      GoRoute(
        path: RegistrationFeeScreen.route,
        builder: (context, state) => const RegistrationFeeScreen(),
      ),
      GoRoute(
        path: PaymentSuccessScreen.route,
        // A receipt cannot be rebuilt without its transaction.
        redirect: (context, state) =>
            state.extra is PaymentSuccessArgs ? null : CustomerHomeScreen.route,
        builder: (context, state) {
          // The page can still be rebuilt, without its extra, while it is being
          // closed or replaced; the redirect above has already moved on.
          final args = state.extra;
          return args is PaymentSuccessArgs
              ? PaymentSuccessScreen(args: args)
              : const SizedBox.shrink();
        },
      ),
      GoRoute(
        path: AdminApprovalScreen.route,
        builder: (context, state) {
          final args = state.extra as AdminApprovalArgs?;
          return AdminApprovalScreen(
            bodyguard: args?.bodyguard,
            isCompanyBodyguardFlow: args?.isCompanyBodyguardFlow ?? false,
          );
        },
      ),
      GoRoute(
        path: AccountStatusScreen.blockedRoute,
        builder: (context, state) =>
            const AccountStatusScreen(isDeleted: false),
      ),
      GoRoute(
        path: AccountStatusScreen.deletedRoute,
        builder: (context, state) => const AccountStatusScreen(isDeleted: true),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainNavigationScreen(navigationShell: navigationShell);
        },
        branches: [
          // Branch 0: Home — every role shares `/home`; the screen is chosen
          // by session role below.
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: CustomerHomeScreen.route,
                builder: (context, state) => BlocBuilder<AuthBloc, AuthState>(
                  builder: (context, authState) {
                    switch (authState.sessionRole) {
                      case UserRole.company:
                        return const CompanyHomeScreen(
                          key: ValueKey(UserRole.company),
                        );
                      case UserRole.guard:
                        return const BodyGuardHomeScreen(
                          key: ValueKey(UserRole.guard),
                        );
                      case UserRole.customer:
                        return const CustomerHomeScreen(
                          key: ValueKey(UserRole.customer),
                        );
                    }
                  },
                ),
              ),
            ],
          ),

          // Branch 1: Bookings
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: BookingListingScreen.route,
                builder: (context, state) => const BookingListingScreen(),
              ),
            ],
          ),

          // Branch 2: Chat
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: ConversationsScreen.route,
                builder: (context, state) => const ConversationsScreen(),
              ),
            ],
          ),

          // Branch 3: Alerts / Notifications
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: NotificationsScreen.route,
                builder: (context, state) => const NotificationsScreen(),
              ),
            ],
          ),

          // Branch 4: Profile
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: ProfileScreen.route,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: EditProfileScreen.route,
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: CompanyEditProfileScreen.route,
        builder: (context, state) => const CompanyEditProfileScreen(),
      ),
      GoRoute(
        path: CompanyInformationScreen.route,
        builder: (context, state) => const CompanyInformationScreen(),
      ),
      GoRoute(
        path: CompanyDocumentsScreen.route,
        builder: (context, state) => const CompanyDocumentsScreen(),
      ),
      GoRoute(
        path: BodyguardsListScreen.route,
        builder: (context, state) {
          final args =
              state.extra as BodyguardsListArgs? ?? const BodyguardsListArgs();
          return BodyguardsListScreen(
            initialTabIndex: args.initialTabIndex,
            initialFilters: args.initialFilters,
            focusSearch: args.focusSearch,
          );
        },
      ),
      GoRoute(
        path: MyGuardsScreen.route,
        builder: (context, state) => const MyGuardsScreen(),
      ),
      GoRoute(
        path: PromotionsScreen.route,
        builder: (context, state) => PromotionsScreen(
          initialTab: switch (state.extra) {
            final PromotionTab tab => tab,
            _ => PromotionTab.current,
          },
        ),
      ),
      GoRoute(
        path: PromotionFormScreen.route,
        builder: (context, state) => PromotionFormScreen(
          args: state.extra as PromotionFormArgs? ?? const PromotionFormArgs(),
        ),
      ),
      GoRoute(
        path: CompanyDetailsScreen.route,
        builder: (context, state) {
          return CompanyDetailsScreen(company: state.extra as CompanyModel?);
        },
      ),
      GoRoute(
        path: BodyGuardProfileScreen.route,
        builder: (context, state) {
          final initialTabIndex =
              int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
          return BodyGuardProfileScreen(
            bodyguard: state.extra as BodyGuardModel?,
            initialTabIndex: initialTabIndex,
          );
        },
      ),
      GoRoute(
        path: '/customer-bodyguard-profile',
        builder: (context, state) {
          final args = _guardDetailsArgs(state);
          return GuardDetailScreen(
            id: args.bodyguardId,
            bodyguard: args.preview,
            isCompanyView: false,
          );
        },
      ),
      GoRoute(
        path: GuardDetailScreen.route,
        builder: (context, state) {
          final args = _guardDetailsArgs(state);
          final initialTabIndex =
              int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0;
          return GuardDetailScreen(
            id: args.bodyguardId,
            bodyguard: args.preview,
            isCompanyView: args.isCompanyView,
            initialTabIndex: initialTabIndex,
          );
        },
      ),
      GoRoute(
        path: MyBankDetailsScreen.route,
        builder: (context, state) => const MyBankDetailsScreen(),
      ),
      GoRoute(
        path: WithdrawalHistoryScreen.route,
        builder: (context, state) => const WithdrawalHistoryScreen(),
      ),
      GoRoute(
        path: MyWalletScreen.route,
        builder: (context, state) => const MyWalletScreen(),
      ),
      GoRoute(
        path: AllServicesScreen.route,
        builder: (context, state) => const AllServicesScreen(),
      ),
      GoRoute(
        path: SearchBodyguardsScreen.route,
        builder: (context, state) {
          final args =
              state.extra as SearchBodyguardsArgs? ??
              const SearchBodyguardsArgs();
          return SearchBodyguardsScreen(
            initialFilters: args.initialFilters,
            returnResult: args.returnResult,
            lockCompany: args.lockCompany,
            lockArea: args.lockArea,
            lockAvailability: args.lockAvailability,
          );
        },
      ),
      GoRoute(
        path: CompanyBodyguardsScreen.route,
        builder: (context, state) => const CompanyBodyguardsScreen(),
      ),
      GoRoute(
        path: ChatScreen.route,
        redirect: (_, state) =>
            state.extra is ChatArgs ? null : ConversationsScreen.route,
        builder: (context, state) => ChatScreen(args: state.extra! as ChatArgs),
      ),
      GoRoute(
        path: ChangePasswordScreen.route,
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: MembershipPlansScreen.route,
        builder: (context, state) {
          final queryModeStr = state.uri.queryParameters['mode'];
          final queryMode = queryModeStr != null
              ? MembershipPlanMode.values.fromValue(queryModeStr)
              : null;

          final args = state.extra as MembershipPlanArgs?;
          var mode = queryMode ?? args?.mode;
          final bookingAmount = args?.bookingAmount;
          final operativeName = args?.operativeName;
          var activeMembership = args?.activeMembership;

          final authState = context.read<AuthBloc>().state;

          // If not specified, default to onboarding if no plan is active, else profile
          mode ??= (activeMembership ?? authState.activeMembership) != null
              ? MembershipPlanMode.profile
              : MembershipPlanMode.onboarding;

          activeMembership ??= authState.activeMembership;

          return MembershipPlansScreen(
            mode: mode,
            bookingAmount: bookingAmount,
            operativeName: operativeName,
            activeMembership: activeMembership,
          );
        },
      ),
      GoRoute(
        path: LegalContentScreen.privacyPolicyRoute,
        builder: (context, state) {
          return LegalContentScreen(
            type: ContentType.privacyPolicy,
            role: state.extra as UserRole?,
          );
        },
      ),
      GoRoute(
        path: LegalContentScreen.termsRoute,
        builder: (context, state) {
          return LegalContentScreen(
            type: ContentType.terms,
            role: state.extra as UserRole?,
          );
        },
      ),
      GoRoute(
        path: CompanyBookingScreen.route,
        builder: (context, state) {
          final extra = state.extra;
          return CompanyBookingScreen(
            company: extra is CompanyModel ? extra : null,
            initialBodyguard: extra is BodyGuardModel ? extra : null,
          );
        },
      ),
      GoRoute(
        path: CompanyGuardPickerScreen.route,
        builder: (context, state) {
          return CompanyGuardPickerScreen(
            args: state.extra as CompanyGuardPickerArgs,
          );
        },
      ),
      GoRoute(
        path: CompanyGuardSelectionScreen.route,
        builder: (context, state) {
          return CompanyGuardSelectionScreen(
            args: state.extra as CompanyGuardSelectionArgs,
          );
        },
      ),
      GoRoute(
        path: GuardBookingScreen.route,
        builder: (context, state) {
          // One guard, or the guards picked from a company.
          final extra = state.extra;
          return GuardBookingScreen(
            bodyguards: extra is List<BodyGuardModel>
                ? extra
                : [extra! as BodyGuardModel],
          );
        },
      ),
      GoRoute(
        path: BookingDetailScreen.route,
        builder: (context, state) {
          final id =
              state.pathParameters['id'] ?? (state.extra as String? ?? '');
          return BookingDetailScreen(bookingId: id);
        },
      ),
      GoRoute(
        path: BookingTrackingScreen.route,
        builder: (context, state) =>
            BookingTrackingScreen(bookingId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: BlockedUsersScreen.route,
        builder: (context, state) => const BlockedUsersScreen(),
      ),
      GoRoute(
        path: ContactUsScreen.route,
        builder: (context, state) =>
            ContactUsScreen(args: state.extra as ContactUsArgs?),
      ),
    ],
  );
}
