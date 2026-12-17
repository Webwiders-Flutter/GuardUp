import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_constants.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/booking/booking.dart';
import '/features/company/company.dart';
import '/features/promotions/promotions.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/pagination/pagination.state.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '../widgets/customer_header.widget.dart';
import '../widgets/customer_services_row.widget.dart';
import 'all_services.screen.dart';
import 'bodyguards_list.screen.dart';
import '/shared/functionalities/device_location/device_location.dart';
import '../widgets/customer_origin_listener.widget.dart';
import '/core/extensions/localization.extension.dart';

/// Screen 1: Primary Customer Home Screen displaying greeting, search bar,
/// quick filters, elite promo banner, services, top security companies,
/// and top bodyguards.
class CustomerHomeScreen extends StatelessWidget {
  /// Shared `/home` route: one shell tab whose builder in `app_router.dart`
  /// shows the customer, company or bodyguard home based on the session role.
  static const route = '/home';

  const CustomerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) {
            // Solo guards only (no company); company-managed guards are
            // listed through their company. Featured → rating → nearest to
            // the customer; waits for the location (CustomerOriginListener).
            final location = context.read<DeviceLocationCubit>().state;
            final bloc = sl<BodyguardsBloc>(
              param1: BodyguardFilters.customerDefault
                  .copyWith(ownership: BodyguardOwnership.solo)
                  .withCustomerOrigin(location.point),
              param2: AppConstants.homePreviewLimit,
            );
            if (location.isSettled) bloc.add(const PaginationLoadRequested());
            return bloc;
          },
        ),
        BlocProvider(
          create: (context) {
            final location = context.read<DeviceLocationCubit>().state;
            final bloc = sl<CompaniesBloc>(
              param1: CompanyFilters.customerDefault.copyWith(
                origin: location.point,
              ),
              param2: AppConstants.homePreviewLimit,
            );
            if (location.isSettled) bloc.add(const PaginationLoadRequested());
            return bloc;
          },
        ),
        BlocProvider(
          create: (_) =>
              sl<FeaturedPromotionsBloc>()
                ..add(const FeaturedPromotionsRequested()),
        ),
      ],
      child: const _CustomerHomeView(),
    );
  }
}

class _CustomerHomeView extends StatefulWidget {
  const _CustomerHomeView();

  @override
  State<_CustomerHomeView> createState() => _CustomerHomeViewState();
}

class _CustomerHomeViewState extends State<_CustomerHomeView>
    with SingleTickerProviderStateMixin {
  late final TabController _quickFilterTabController;
  final ValueNotifier<String> _serviceCategoryNotifier = ValueNotifier<String>(
    'all',
  );

  static const int _quickFilterCount = 3;

  late final PaginationController<BodyGuardModel>
  _bodyguardsPaginationController;
  late final PaginationController<CompanyModel> _companiesPaginationController;

  @override
  void initState() {
    super.initState();
    _quickFilterTabController = TabController(
      length: _quickFilterCount,
      vsync: this,
    );

    // Asks for location permission the first time (network fallback).
    context.read<DeviceLocationCubit>().resolve();

    final bodyguardsBloc = context.read<BodyguardsBloc>();
    _bodyguardsPaginationController = PaginationController<BodyGuardModel>(
      initialState: _preview(bodyguardsBloc.state.pagination),
      onRefresh: () async =>
          bodyguardsBloc.add(const PaginationLoadRequested()),
    );

    final companiesBloc = context.read<CompaniesBloc>();
    _companiesPaginationController = PaginationController<CompanyModel>(
      initialState: _preview(companiesBloc.state.pagination),
      onRefresh: () async => companiesBloc.add(const PaginationLoadRequested()),
    );
  }

  PaginationState<T> _preview<T>(PaginationState<T> state) {
    return state.copyWith(
      items: state.items.take(AppConstants.homePreviewLimit).toList(),
      explicitIsLastPage: true,
    );
  }

  @override
  void dispose() {
    _quickFilterTabController.dispose();
    _serviceCategoryNotifier.dispose();
    _bodyguardsPaginationController.dispose();
    _companiesPaginationController.dispose();
    super.dispose();
  }

  void _navigateToSearch() {
    context.push(
      BodyguardsListScreen.route,
      extra: const BodyguardsListArgs(focusSearch: true),
    );
  }

  void _navigateToAllServices() {
    context.push(AllServicesScreen.route);
  }

  void _navigateToAllBodyguards() {
    context.push(BodyguardsListScreen.route);
  }

  void _navigateToAllCompanies() {
    context.push(
      BodyguardsListScreen.route,
      extra: const BodyguardsListArgs(initialTabIndex: 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<BodyguardsBloc, BodyguardsState>(
          listenWhen: (previous, current) =>
              previous.pagination != current.pagination,
          listener: (context, state) => _bodyguardsPaginationController
              .updateState(_preview(state.pagination)),
        ),
        BodyguardsSaveErrorListener(),
        CustomerOriginListener(),
        BlocListener<CompaniesBloc, CompaniesState>(
          listenWhen: (previous, current) =>
              previous.pagination != current.pagination,
          listener: (context, state) => _companiesPaginationController
              .updateState(_preview(state.pagination)),
        ),
      ],
      child: Scaffold(
        backgroundColor: context.colors.transparent,
        appBar: AppAppBar(
          titleWidget: BlocBuilder<AuthBloc, AuthState>(
            builder: (context, state) {
              final name = state.user?.name ?? '';
              return CustomerHeaderWidget(
                userName: name.isNotEmpty ? name : 'Member',
                avatarUrl: state.user?.profileImageUrl ?? '',
              );
            },
          ),
          alignTitle: .left,
          showBackIcon: false,
          showNotificationIcon: true,
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              context.read<BodyguardsBloc>().add(
                const PaginationLoadRequested(),
              );
              context.read<CompaniesBloc>().add(
                const PaginationLoadRequested(),
              );
              context.read<FeaturedPromotionsBloc>().add(
                const FeaturedPromotionsRequested(),
              );
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: context.horizontalEdgeInsets,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSpacing.lg.h,

                  // 2. Search Input Bar (Tapping navigates to Search Bodyguards)
                  AppTextField.search(
                    size: AppInputSize.small,
                    readOnly: true,
                    onTap: _navigateToSearch,
                    decoration: InputDecoration(
                      hintText: context.l10n.searchBodyguardsNearYou,
                      suffixIcon: Padding(
                        padding: AppSpacing.sm.allPadding,
                        child: QuickContainer(
                          w: 36,
                          h: 36,
                          radius: AppRadius.md,
                          color: context.colors.primary.withValues(alpha: 0.12),
                          border: Border.all(
                            color: context.colors.primary.withValues(
                              alpha: 0.35,
                            ),
                            width: 1.0,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.tune_rounded,
                            color: context.colors.primary,
                            size: AppSizes.iconSm,
                          ),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: AppRadius.xl.toBorderRadius,
                        borderSide: BorderSide(
                          color: context.colors.outlineVariant,
                        ),
                      ),
                      fillColor: context.colors.onPrimary,
                    ),
                    style: TextStyle(color: context.colors.onSurface),
                  ),
                  AppSpacing.md.h,

                  // 3. Quick Filter Tabs (Near By, Rated, Available)
                  // AppTabBar.pill(
                  //   controller: _quickFilterTabController,
                  //   tabNames: [
                  //     context.l10n.nearBy,
                  //     context.l10n.rated,
                  //     context.l10n.available,
                  //   ],
                  //   radius: AppRadius.sm,
                  //   height: 38,
                  //   onTap: (index) {
                  //     // Handle filter selection
                  //   },
                  // ),
                  // AppSpacing.lg.h,

                  // 4. Company ads
                  PromoSlider(padding: AppSpacing.xxl.bPadding),

                  // 5. SERVICES Row (Shows up to 10 items with 'View all' opening AllServicesScreen)
                  CustomerServicesRowWidget(
                    selectedCategoryIdNotifier: _serviceCategoryNotifier,
                    onViewAll: _navigateToAllServices,
                    onCategorySelected: (catId) {
                      final filters = catId == 'all'
                          ? BodyguardFilters.customerDefault.copyWith(
                              ownership: BodyguardOwnership.solo,
                            )
                          : BodyguardFilters.customerDefault.copyWith(
                              ownership: BodyguardOwnership.solo,
                              serviceIds: [catId],
                            );
                      context.push(
                        BodyguardsListScreen.route,
                        extra: BodyguardsListArgs(initialFilters: filters),
                      );
                    },
                  ),
                  AppSpacing.xxl.h,

                  // 6. TOP COMPANY Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.l10n.topCompany,
                        style: context.textTheme.labelMedium?.copyWith(
                          letterSpacing: 1.2,
                        ),
                      ),
                      GestureDetector(
                        onTap: _navigateToAllCompanies,
                        behavior: HitTestBehavior.opaque,
                        child: Text(
                          context.l10n.viewAll,
                          style: context.textTheme.labelSmall?.colour(
                            context.colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.sm.h,

                  // Dynamic Company Cards
                  AppPagination<CompanyModel>.list(
                    controller: _companiesPaginationController,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    enablePullToRefresh: false,
                    initialLoaderBuilder: (_) =>
                        const CompanyListSkeleton(itemCount: 2),
                    separatorBuilder: (context, index) => AppSpacing.md.h,
                    itemBuilder: (context, company, index) {
                      return CompanyCard(
                        company: company,
                        onTap: () {
                          context.push(
                            CompanyDetailsScreen.route,
                            extra: company,
                          );
                        },
                        onBookNow: () {
                          context.push(
                            CompanyGuardPickerScreen.route,
                            extra: CompanyGuardPickerArgs(company: company),
                          );
                        },
                      );
                    },
                    emptyBuilder: (context) => Padding(
                      padding: AppSpacing.md.yPadding,
                      child: Center(
                        child: Text(
                          context.l10n.noSecurityCompaniesAvailableRightNow,
                          style: context.textTheme.bodyMedium?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                  AppSpacing.xxl.h,

                  // 7. TOP BODYGUARDS Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.l10n.topBodyguards,
                        style: context.textTheme.labelMedium?.copyWith(
                          letterSpacing: 1.2,
                        ),
                      ),
                      GestureDetector(
                        onTap: _navigateToAllBodyguards,
                        behavior: HitTestBehavior.opaque,
                        child: Text(
                          context.l10n.viewAll,
                          style: context.textTheme.labelSmall?.colour(
                            context.colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.sm.h,

                  // Dynamic Bodyguards Roster (Home Spotlight)
                  AppPagination<BodyGuardModel>.list(
                    controller: _bodyguardsPaginationController,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    enablePullToRefresh: false,
                    initialLoaderBuilder: (_) =>
                        const BodyGuardListSkeleton(itemCount: 3),
                    separatorBuilder: (context, index) => AppSpacing.md.h,
                    itemBuilder: (context, guard, index) {
                      return BodyGuardCard(
                        bodyguard: guard,
                        role: UserRole.customer,
                        onTap: () {
                          context.push(GuardDetailScreen.route, extra: guard);
                        },
                        onSaveToggle: () => context.read<BodyguardsBloc>().add(
                          BodyguardSaveToggled(guard),
                        ),
                        onBookNow: () {
                          context.push(GuardBookingScreen.route, extra: guard);
                        },
                      );
                    },
                    emptyBuilder: (context) => Padding(
                      padding: AppSpacing.md.yPadding,
                      child: Center(
                        child: Text(
                          context.l10n.noActiveBodyguardsAvailableRightNow,
                          style: context.textTheme.bodyMedium?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),

                  AppSpacing.xxl.h,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
