import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '/app/routes/auth_refresh_listenable.dart';
import '/app/screens/admin_shell.dart';
import '/app/routes/admin_navigation.dart';
import '/app/screens/not_found_screen.dart';
import '/core/enums/language.enum.dart';
import '/features/admin_access/di/admin_access.providers.dart';
import '/features/admin_access/presentation/screens/admin_roles_management.screen.dart';
import '/features/admin_access/presentation/screens/sub_admins_management.screen.dart';
import '/features/ask_guardup/ask_guardup.dart';
import '/features/auth/di/auth.providers.dart';
import '/features/auth/presentation/screens/login.screen.dart';
import '/features/auth/presentation/screens/profile.screen.dart';
import '/features/bookings/data/enums/booking_status.enum.dart';
import '/features/bookings/data/models/booking_filters.model.dart';
import '/features/bookings/presentation/screens/bookings_management.screen.dart';
import '/features/transactions/data/enums/transaction_reason.enum.dart';
import '/features/transactions/data/enums/transaction_status.enum.dart';
import '/features/transactions/data/models/transaction_filters.model.dart';
import '/features/transactions/presentation/screens/transactions_management.screen.dart';
import '/features/withdrawals/data/enums/withdrawal_status.enum.dart';
import '/features/withdrawals/presentation/screens/withdrawals_management.screen.dart';
import '/features/promotions/data/enums/promotion_status.enum.dart';
import '/features/reports/data/enums/user_report_status.enum.dart';
import '/features/reports/data/models/user_report_filters.model.dart';
import '/features/reports/presentation/screens/user_reports_management.screen.dart';
import '/features/promotions/data/models/promotion_filters.model.dart';
import '/features/promotions/presentation/screens/promotions_management.screen.dart';
import '/features/dashboard/presentation/screens/dashboard.screen.dart';
import '/features/document-type/presentation/screens/document_type_management.screen.dart';
import '/features/download/presentation/screens/public_download.screen.dart';
import '/features/help-support/presentation/screens/help_support_management.screen.dart';
import '/features/legal/data/enums/content_type.enum.dart';
import '/features/legal/data/models/faq.model.dart';
import '/features/legal/presentation/screens/content_management.screen.dart';
import '/features/legal/presentation/screens/faq.form.dart';
import '/features/legal/presentation/screens/faq_management.screen.dart';
import '/features/legal/presentation/screens/public_legal.screen.dart';
import '/features/location_share/presentation/screens/location_share.screen.dart';
import '/features/location_view/presentation/screens/location_view.screen.dart';
import '/features/membership/presentation/screens/membership_plan_details.screen.dart';
import '/features/membership/presentation/screens/membership_plan_management.screen.dart';
import '/features/notifications/presentation/screens/notification_management.screen.dart';
import '/features/services/presentation/screens/services_management.screen.dart';
import '/features/settings/presentation/screens/admin_settings.screen.dart';
import '/features/company_bodyguards/presentation/screens/company_bodyguards_management.screen.dart';
import '/features/users/data/enums/user_role.enum.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/features/users/presentation/screens/users_management.screen.dart';

final class AppRouter {
  AppRouter._();

  /// Root navigator, for UI opened from outside a page (e.g. a side panel
  /// opened by tapping a foreground notification banner).
  static final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>();

  static final goRouterProvider = Provider<GoRouter>((ref) {
    final authRepository = ref.read(authRepositoryProvider);
    final authRefresh = ref.read(authRefreshProvider);

    final router = GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: LoginScreen.route,
      refreshListenable: authRefresh,
      errorPageBuilder: (context, state) =>
          const NoTransitionPage(child: NotFoundScreen()),

      redirect: (context, state) {
        final isAuthenticated = authRepository.isAuthenticated;

        final isLoginRoute = state.matchedLocation == LoginScreen.route;
        final isDownloadRoute =
            state.matchedLocation == PublicDownloadScreen.route;
        final isPublicRoute =
            isDownloadRoute ||
            state.matchedLocation.startsWith(PublicLegalScreen.pathPrefix) ||
            state.matchedLocation.startsWith(LocationShareScreen.pathPrefix) ||
            state.matchedLocation.startsWith(LocationViewScreen.pathPrefix);

        // Not logged in and accessing protected route
        if (!isAuthenticated && !isLoginRoute && !isPublicRoute) {
          return LoginScreen.route;
        }

        // Logged in and accessing login
        if (isAuthenticated && isLoginRoute) {
          return DashboardScreen.route;
        }

        // Signed in, but the page is not part of this admin's permissions:
        // send them to the first page they can open. While the session loads
        // (or failed) nothing is known, and the shell shows that state.
        final session = ref.read(adminSessionControllerProvider).value;
        if (isAuthenticated &&
            !isPublicRoute &&
            session != null &&
            !AdminNavigation.isAllowed(session, state.matchedLocation)) {
          final home = AdminNavigation.homeFor(session);
          // Nothing is open to this account: stay put instead of looping.
          return home == state.matchedLocation ? null : home;
        }

        return null;
      },

      routes: [
        GoRoute(
          path: PublicDownloadScreen.route,
          builder: (context, state) => const PublicDownloadScreen(),
        ),

        GoRoute(
          path: LocationShareScreen.route,
          builder: (context, state) =>
              LocationShareScreen(token: state.pathParameters['token'] ?? ''),
        ),

        GoRoute(
          path: LocationViewScreen.route,
          builder: (context, state) =>
              LocationViewScreen(token: state.pathParameters['token'] ?? ''),
        ),

        GoRoute(
          path: LoginScreen.route,
          builder: (context, state) => const LoginScreen(),
        ),

        GoRoute(
          path: PublicLegalScreen.route,
          builder: (context, state) {
            final contentType =
                ContentType.tryFromSlug(state.pathParameters['contentType']) ??
                ContentType.terms;
            final role =
                UserRoleType.tryFromSlug(state.pathParameters['role']) ??
                UserRoleType.customer;
            final language =
                LanguageType.tryFromString(state.pathParameters['language']) ??
                LanguageType.english;
            return PublicLegalScreen(
              initialContentType: contentType,
              initialRole: role,
              initialLanguage: language,
            );
          },
        ),

        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) {
            return AdminShell(navigationShell: navigationShell);
          },
          branches: [
            // 1. Dashboard
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: DashboardScreen.route,
                  builder: (context, state) => const DashboardScreen(),
                ),
              ],
            ),

            // 2. Bookings (Operations)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: BookingsManagementScreen.route,
                  builder: (context, state) => BookingsManagementScreen(
                    partyFilter: switch (state.extra) {
                      final BookingPartyFilter filter => filter,
                      _ => null,
                    },
                    initialStatus: BookingStatus.fromApi(
                      state.uri.queryParameters[BookingsManagementScreen
                          .statusQueryParam],
                    ),
                  ),
                ),
              ],
            ),

            // Transactions (Operations)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: TransactionsManagementScreen.route,
                  builder: (context, state) => TransactionsManagementScreen(
                    scopeFilter: switch (state.extra) {
                      final TransactionScopeFilter filter => filter,
                      _ => null,
                    },
                    initialStatus: TransactionStatus.fromApi(
                      state.uri.queryParameters[TransactionsManagementScreen
                          .statusQueryParam],
                    ),
                    initialReason: TransactionReason.fromApi(
                      state.uri.queryParameters[TransactionsManagementScreen
                          .reasonQueryParam],
                    ),
                  ),
                ),
              ],
            ),

            // Withdrawals (Operations)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: WithdrawalsManagementScreen.route,
                  builder: (context, state) => WithdrawalsManagementScreen(
                    initialStatus: WithdrawalStatus.fromApi(
                      state.uri.queryParameters[WithdrawalsManagementScreen
                          .statusQueryParam],
                    ),
                  ),
                ),
              ],
            ),

            // User reports (Operations)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: UserReportsManagementScreen.route,
                  builder: (context, state) => UserReportsManagementScreen(
                    bookingFilter: switch (state.extra) {
                      final ReportBookingFilter filter => filter,
                      _ => null,
                    },
                    initialStatus: UserReportStatus.fromApi(
                      state.uri.queryParameters[UserReportsManagementScreen
                          .statusQueryParam],
                    ),
                  ),
                ),
              ],
            ),

            // Company ads (Operations)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: PromotionsManagementScreen.route,
                  builder: (context, state) => PromotionsManagementScreen(
                    companyFilter: switch (state.extra) {
                      final PromotionCompanyFilter filter => filter,
                      _ => null,
                    },
                    initialFilter: (
                      status: PromotionStatus.fromApi(
                        state.uri.queryParameters[PromotionsManagementScreen
                            .statusQueryParam],
                      ),
                      expired:
                          state.uri.queryParameters[PromotionsManagementScreen
                              .expiredQueryParam] ==
                          'true',
                    ),
                  ),
                ),
              ],
            ),

            // 3. Users: /users/<role>/<status> for every list in
            //    UsersManagementScreen.listsByRole, plus /users/detail/:id
            //    and /users/company-bodyguards/<status>.
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: UsersManagementScreen.route,
                  redirect: (context, state) =>
                      state.uri.path == UsersManagementScreen.route
                      ? UsersManagementScreen.defaultLocation
                      : null,
                  routes: [
                    for (final MapEntry(key: role, value: statuses)
                        in UsersManagementScreen.listsByRole.entries)
                      GoRoute(
                        path: role.slug,
                        builder: (context, state) =>
                            UsersManagementScreen(role: role),
                        routes: [
                          for (final status in statuses)
                            GoRoute(
                              path: status.slug,
                              builder: (context, state) =>
                                  UsersManagementScreen(
                                    role: role,
                                    status: status,
                                  ),
                            ),
                          if (role == UserRoleType.guard ||
                              role == UserRoleType.company) ...[
                            GoRoute(
                              path: 'featured',
                              builder: (context, state) =>
                                  UsersManagementScreen(
                                    role: role,
                                    status: UsersManagementScreen.defaultStatus,
                                    featuredOnly: true,
                                  ),
                            ),
                            GoRoute(
                              path: 'expired-requests',
                              builder: (context, state) =>
                                  UsersManagementScreen(
                                    role: role,
                                    expiredRequestsOnly: true,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    GoRoute(
                      path: CompanyBodyguardsManagementScreen.path,
                      builder: (context, state) {
                        final extra = state.extra;
                        final companyFilter =
                            extra is ({String companyId, String? companyName})
                            ? extra
                            : null;
                        return CompanyBodyguardsManagementScreen(
                          companyId: companyFilter?.companyId,
                          companyName: companyFilter?.companyName,
                        );
                      },
                      routes: [
                        for (final status
                            in CompanyBodyguardsManagementScreen.statuses)
                          GoRoute(
                            path: status.slug,
                            builder: (context, state) {
                              final extra = state.extra;
                              final companyFilter =
                                  extra
                                      is ({
                                        String companyId,
                                        String? companyName,
                                      })
                                  ? extra
                                  : null;
                              return CompanyBodyguardsManagementScreen(
                                status: status,
                                companyId: companyFilter?.companyId,
                                companyName: companyFilter?.companyName,
                              );
                            },
                          ),
                        GoRoute(
                          path: 'featured',
                          builder: (context, state) {
                            final extra = state.extra;
                            final companyFilter =
                                extra
                                    is ({String companyId, String? companyName})
                                ? extra
                                : null;
                            return CompanyBodyguardsManagementScreen(
                              status: CompanyBodyguardsManagementScreen
                                  .defaultStatus,
                              featuredOnly: true,
                              companyId: companyFilter?.companyId,
                              companyName: companyFilter?.companyName,
                            );
                          },
                        ),
                        GoRoute(
                          path: 'expired-requests',
                          builder: (context, state) {
                            final extra = state.extra;
                            final companyFilter =
                                extra
                                    is ({String companyId, String? companyName})
                                ? extra
                                : null;
                            return CompanyBodyguardsManagementScreen(
                              expiredRequestsOnly: true,
                              companyId: companyFilter?.companyId,
                              companyName: companyFilter?.companyName,
                            );
                          },
                        ),
                      ],
                    ),
                    GoRoute(
                      path: UserDetailsScreen.path,
                      builder: (context, state) => UserDetailsScreen(
                        userId: state.pathParameters['id']!,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // 3. Services
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: ServicesManagementScreen.route,
                  builder: (context, state) => const ServicesManagementScreen(),
                ),
              ],
            ),

            // 4. Document types
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: DocumentTypeManagementScreen.route,
                  builder: (context, state) =>
                      const DocumentTypeManagementScreen(),
                ),
              ],
            ),

            // 5. Membership plans
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: MembershipPlanManagementScreen.route,
                  builder: (context, state) =>
                      const MembershipPlanManagementScreen(),
                  routes: [
                    GoRoute(
                      path: MembershipPlanDetailsScreen.path,
                      builder: (context, state) => MembershipPlanDetailsScreen(
                        planId: state.pathParameters['id']!,
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // 6. Settings
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AdminSettingsScreen.route,
                  builder: (context, state) => AdminSettingsScreen(
                    sectionRequest: switch (state.extra) {
                      final SettingsSectionRequest request => request,
                      _ => null,
                    },
                  ),
                ),
              ],
            ),

            // 7. Notifications
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: NotificationManagementScreen.route,
                  builder: (context, state) =>
                      const NotificationManagementScreen(),
                ),
              ],
            ),

            // 8. Help & Support + FAQs
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: HelpSupportManagementScreen.route,
                  builder: (context, state) =>
                      const HelpSupportManagementScreen(),
                ),
                GoRoute(
                  path: FaqManagementScreen.route,
                  builder: (context, state) => const FaqManagementScreen(),
                  routes: [
                    GoRoute(
                      path: FaqFormScreen.addPath,
                      builder: (context, state) => const FaqFormScreen(),
                    ),
                    GoRoute(
                      path: FaqFormScreen.editPath,
                      builder: (context, state) {
                        final faq = state.extra as Faq?;
                        return FaqFormScreen(faq: faq);
                      },
                    ),
                  ],
                ),
              ],
            ),

            // 9. Profile
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: ProfileScreen.route,
                  builder: (context, state) => const ProfileScreen(),
                ),
              ],
            ),

            // Ask GuardUp (opened from the top bar). Reachable by URL even
            // while its entry points are hidden.
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AskGuardUpScreen.route,
                  builder: (context, state) => const AskGuardUpScreen(),
                ),
              ],
            ),

            // 10. Admin roles and sub-admins (super admin only)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AdminRolesManagementScreen.route,
                  builder: (context, state) =>
                      const AdminRolesManagementScreen(),
                ),
                GoRoute(
                  path: SubAdminsManagementScreen.route,
                  builder: (context, state) =>
                      const SubAdminsManagementScreen(),
                ),
              ],
            ),

            // 11. Policies & legal content: /content/<type>
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: ContentManagementScreen.route,
                  redirect: (context, state) =>
                      state.uri.path == ContentManagementScreen.route
                      ? ContentManagementScreen.location(ContentType.terms)
                      : null,
                  routes: [
                    for (final type in ContentType.values)
                      GoRoute(
                        path: type.slug,
                        builder: (context, state) => ContentManagementScreen(
                          key: ValueKey(type),
                          initialType: type,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );

    // The guard above reads the session: run it again once the permissions
    // load or change.
    ref.listen(adminSessionControllerProvider, (_, _) => router.refresh());

    return router;
  });
}
