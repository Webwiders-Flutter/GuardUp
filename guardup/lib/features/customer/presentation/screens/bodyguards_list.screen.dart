import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/features/customer/customer.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_durations.dart';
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
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/navigation/app_tab_bar.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '../widgets/customer_origin_listener.widget.dart';
import '/core/extensions/localization.extension.dart';

/// Route arguments for [BodyguardsListScreen].
final class BodyguardsListArgs {
  const BodyguardsListArgs({
    this.initialTabIndex = 0,
    this.initialFilters,
    this.focusSearch = false,
  });

  final int initialTabIndex;
  final BodyguardFilters? initialFilters;
  final bool focusSearch;
}

/// All Bodyguards & Security Roster listing screen featuring live search,
/// Solo vs Company mode toggling with [AppTabBar.pill], and paginated feeds using [AppPagination].
class BodyguardsListScreen extends StatelessWidget {
  static const route = '/customer-body-guard';

  final int initialTabIndex;
  final BodyguardFilters? initialFilters;
  final bool focusSearch;

  const BodyguardsListScreen({
    super.key,
    this.initialTabIndex = 0,
    this.initialFilters,
    this.focusSearch = false,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveFilters =
        initialFilters ??
        BodyguardFilters.customerDefault.copyWith(
          ownership: BodyguardOwnership.solo,
        );

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) {
            // Solo guards only (no company) by default; custom filters can
            // specify a companyId. Distances from the chosen search area, or
            // else the customer's location (CustomerOriginListener).
            final location = context.read<DeviceLocationCubit>().state;
            final filters = effectiveFilters.withCustomerOrigin(location.point);
            final bloc = sl<BodyguardsBloc>(param1: filters);
            if (location.isSettled || filters.area != null) {
              bloc.add(const PaginationLoadRequested());
            }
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
            );
            if (location.isSettled) bloc.add(const PaginationLoadRequested());
            return bloc;
          },
        ),
      ],
      child: _BodyguardsListView(
        initialTabIndex: initialTabIndex,
        focusSearch: focusSearch,
      ),
    );
  }
}

class _BodyguardsListView extends StatefulWidget {
  final int initialTabIndex;
  final bool focusSearch;

  const _BodyguardsListView({
    required this.initialTabIndex,
    this.focusSearch = false,
  });

  @override
  State<_BodyguardsListView> createState() => _BodyguardsListViewState();
}

class _BodyguardsListViewState extends State<_BodyguardsListView>
    with SingleTickerProviderStateMixin {
  late final TabController _quickFilterTabController;
  final TextEditingController _searchController = TextEditingController();

  static const List<String> _quickFilters = ['Solo', 'Company'];

  Timer? _searchDebounce;

  late final PaginationController<BodyGuardModel> _guardsPaginationController;
  late final PaginationController<CompanyModel> _companiesPaginationController;

  @override
  void initState() {
    super.initState();
    _quickFilterTabController = TabController(
      length: _quickFilters.length,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, _quickFilters.length - 1),
    );

    context.read<DeviceLocationCubit>().resolve();

    final guardsBloc = context.read<BodyguardsBloc>();
    _guardsPaginationController = PaginationController<BodyGuardModel>(
      initialState: guardsBloc.state.pagination,
      onRefresh: () async => guardsBloc.add(const PaginationLoadRequested()),
      onLoadMore: () async =>
          guardsBloc.add(const PaginationNextPageRequested()),
    );

    final companiesBloc = context.read<CompaniesBloc>();
    _companiesPaginationController = PaginationController<CompanyModel>(
      initialState: companiesBloc.state.pagination,
      onRefresh: () async => companiesBloc.add(const PaginationLoadRequested()),
      onLoadMore: () async =>
          companiesBloc.add(const PaginationNextPageRequested()),
    );

    _searchController.addListener(_handleSearch);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.removeListener(_handleSearch);
    _searchController.dispose();
    _quickFilterTabController.dispose();
    _guardsPaginationController.dispose();
    _companiesPaginationController.dispose();
    super.dispose();
  }

  void _handleSearch() {
    final query = _searchController.text.trim();

    _searchDebounce?.cancel();
    _searchDebounce = Timer(AppDurations.slow, () {
      if (!mounted) return;
      context.read<BodyguardsBloc>().add(PaginationSearchChanged(query));
      context.read<CompaniesBloc>().add(PaginationSearchChanged(query));
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<BodyguardsBloc, BodyguardsState>(
          listenWhen: (previous, current) =>
              previous.pagination != current.pagination,
          listener: (context, state) =>
              _guardsPaginationController.updateState(state.pagination),
        ),
        BodyguardsSaveErrorListener(),
        CustomerOriginListener(),
        BlocListener<CompaniesBloc, CompaniesState>(
          listenWhen: (previous, current) =>
              previous.pagination != current.pagination,
          listener: (context, state) =>
              _companiesPaginationController.updateState(state.pagination),
        ),
      ],
      child: Scaffold(
        backgroundColor: context.colors.transparent,
        appBar: AppAppBar.transparent(
          title: context.l10n.bodyguards,
          showBackIcon: true,
          alignTitle: AlignTitle.center,
          onBackTap: () => context.pop(),
        ),
        body: Column(
          children: [
            // Top Search & Mode Switcher
            Padding(
              padding: context.horizontalEdgeInsets,
              child: Column(
                children: [
                  AppSpacing.sm.h,

                  // Search Input with Luxury Tune/Filter Suffix (Solo tab only)
                  ListenableBuilder(
                    listenable: _quickFilterTabController,
                    builder: (context, _) {
                      return AppTextField.search(
                        controller: _searchController,
                        autofocus: widget.focusSearch,
                        size: AppInputSize.small,
                        decoration: InputDecoration(
                          hintText: context.l10n.searchByNameOrServiceArea,
                          suffixIcon: _quickFilterTabController.index == 0
                              ? Builder(
                                  builder: (context) {
                                    final hasFilters = context
                                        .select<BodyguardsBloc, bool>(
                                          (bloc) => bloc.state.filters
                                              .hasUserFilters(),
                                        );
                                    return Padding(
                                      padding: AppSpacing.sm.allPadding,
                                      child: Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          QuickContainer(
                                            onTap: () async {
                                              final currentFilters = context
                                                  .read<BodyguardsBloc>()
                                                  .state
                                                  .filters;
                                              final updatedFilters =
                                                  await context.push<
                                                    BodyguardFilters
                                                  >(
                                                    SearchBodyguardsScreen
                                                        .route,
                                                    extra: SearchBodyguardsArgs(
                                                      initialFilters:
                                                          currentFilters,
                                                      returnResult: true,
                                                    ),
                                                  );
                                              if (updatedFilters != null &&
                                                  context.mounted) {
                                                context
                                                    .read<BodyguardsBloc>()
                                                    .add(
                                                      BodyguardsFiltersChanged(
                                                        updatedFilters,
                                                      ),
                                                    );
                                                if (_quickFilterTabController
                                                        .index !=
                                                    0) {
                                                  _quickFilterTabController
                                                      .animateTo(0);
                                                }
                                              }
                                            },
                                            w: 36,
                                            h: 36,
                                            radius: AppRadius.md,
                                            color: context.colors.primary
                                                .withValues(alpha: 0.12),
                                            border: Border.all(
                                              color: context.colors.primary
                                                  .withValues(alpha: 0.35),
                                              width: 1.0,
                                            ),
                                            alignment: Alignment.center,
                                            child: Icon(
                                              Icons.tune_rounded,
                                              color: context.colors.primary,
                                              size: AppSizes.iconSm,
                                            ),
                                          ),
                                          if (hasFilters)
                                            Positioned(
                                              top: -2,
                                              right: -2,
                                              child: Container(
                                                width: 8,
                                                height: 8,
                                                decoration: BoxDecoration(
                                                  color: context.colors.primary,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  },
                                )
                              : null,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: AppRadius.xl.toBorderRadius,
                            borderSide: BorderSide(
                              color: context.colors.outlineVariant,
                            ),
                          ),
                          fillColor: context.colors.onPrimary,
                        ),
                        style: TextStyle(color: context.colors.onSurface),
                      );
                    },
                  ),
                  Divider(color: context.colors.outlineVariant, height: 25),

                  // Solo vs Company Pill Tabs
                  AppTabBar.pill(
                    controller: _quickFilterTabController,
                    tabNames: _quickFilters,
                    radius: AppRadius.sm,
                    height: 38,
                  ),
                  AppSpacing.md.h,
                ],
              ),
            ),

            // Tab Content Views
            Expanded(
              child: TabBarView(
                controller: _quickFilterTabController,
                children: [
                  _buildSoloGuardsList(context),
                  _buildCompaniesList(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Solo Bodyguards Tab (AppPagination + BodyGuardCard) ────────────────────

  Widget _buildSoloGuardsList(BuildContext context) {
    return AppPagination<BodyGuardModel>.list(
      controller: _guardsPaginationController,
      padding: context.horizontalEdgeInsets.add(
        const EdgeInsets.only(bottom: AppSpacing.xxl),
      ),
      separatorBuilder: (context, index) => AppSpacing.md.h,
      initialLoaderBuilder: (context) =>
          const BodyGuardListSkeleton(itemCount: 4),
      emptyBuilder: (context) => Center(
        child: Padding(
          padding: AppSpacing.xl.allPadding,
          child: Text(
            context.l10n.noActiveBodyguardsFound,
            style: context.textTheme.bodyMedium?.colour(
              context.colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
      itemBuilder: (context, guard, index) {
        return BodyGuardCard(
          bodyguard: guard,
          // Matches the order: distances from the searched area.
          distanceOrigin: context
              .read<BodyguardsBloc>()
              .state
              .filters
              .area
              ?.point,
          isCompact: false,
          role: UserRole.customer,
          onTap: () {
            context.push(GuardDetailScreen.route, extra: guard);
          },
          onSaveToggle: () =>
              context.read<BodyguardsBloc>().add(BodyguardSaveToggled(guard)),
          onBookNow: () {
            context.push(GuardBookingScreen.route, extra: guard);
          },
        );
      },
    );
  }

  // ── Companies Tab (AppPagination + CompanyCard) ────────────────────────────

  Widget _buildCompaniesList(BuildContext context) {
    return AppPagination<CompanyModel>.list(
      controller: _companiesPaginationController,
      padding: context.horizontalEdgeInsets.add(
        const EdgeInsets.only(bottom: AppSpacing.xxl),
      ),
      initialLoaderBuilder: (_) => const CompanyListSkeleton(itemCount: 4),
      separatorBuilder: (context, index) => AppSpacing.md.h,
      emptyBuilder: (context) => Center(
        child: Padding(
          padding: AppSpacing.xl.allPadding,
          child: Text(
            context.l10n.noCompaniesFound,
            style: context.textTheme.bodyMedium?.colour(
              context.colors.onSurfaceVariant,
            ),
          ),
        ),
      ),
      itemBuilder: (context, comp, index) {
        return CompanyCard(
          company: comp,
          onTap: () {
            context.push(CompanyDetailsScreen.route, extra: comp);
          },
          onBookNow: () {
            context.push(
              CompanyGuardPickerScreen.route,
              extra: CompanyGuardPickerArgs(company: comp),
            );
          },
        );
      },
    );
  }
}
