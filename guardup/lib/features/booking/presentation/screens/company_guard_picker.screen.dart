import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/company/company.dart';
import '/features/customer/customer.dart';
import '/features/customer/presentation/widgets/customer_origin_listener.widget.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/state/app_state_view.dart';
import 'guard_booking.screen.dart';

/// Typed route arguments for [CompanyGuardPickerScreen].
class CompanyGuardPickerArgs {
  const CompanyGuardPickerArgs({this.company, this.initialBodyguard});

  final CompanyModel? company;

  /// Guard to start with selected.
  final BodyGuardModel? initialBodyguard;
}

/// Step 1 of booking a company: pick one or more of its guards. Next opens
/// [GuardBookingScreen] for the chosen guards, where the dates, hours and
/// location are picked and the guards' availability is checked.
class CompanyGuardPickerScreen extends StatelessWidget {
  static const route = '/company-guard-picker';

  const CompanyGuardPickerScreen({super.key, required this.args});

  final CompanyGuardPickerArgs args;

  @override
  Widget build(BuildContext context) {
    final companyId = args.company?.id ?? args.initialBodyguard?.companyId;

    return BlocProvider(
      create: (context) {
        final location = context.read<DeviceLocationCubit>().state;
        final filters = BodyguardFilters.customerDefault
            .copyWith(
              ownership: BodyguardOwnership.companyManaged,
              companyIds: companyId == null ? null : [companyId],
            )
            .withCustomerOrigin(location.point);
        final bloc = sl<BodyguardsBloc>(param1: filters);
        if (location.isSettled) bloc.add(const PaginationLoadRequested());
        return bloc;
      },
      child: _CompanyGuardPickerView(args: args),
    );
  }
}

class _CompanyGuardPickerView extends StatefulWidget {
  const _CompanyGuardPickerView({required this.args});

  final CompanyGuardPickerArgs args;

  @override
  State<_CompanyGuardPickerView> createState() =>
      _CompanyGuardPickerViewState();
}

class _CompanyGuardPickerViewState extends State<_CompanyGuardPickerView> {
  final _searchController = TextEditingController();
  late final ValueNotifier<Map<String, BodyGuardModel>> _selectedNotifier;
  late final PaginationController<BodyGuardModel> _paginationController;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    final initial = widget.args.initialBodyguard;
    _selectedNotifier = ValueNotifier<Map<String, BodyGuardModel>>({
      for (final guard in [?initial]) guard.id: guard,
    });

    context.read<DeviceLocationCubit>().resolve();
    final bloc = context.read<BodyguardsBloc>();
    _paginationController = PaginationController<BodyGuardModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async => bloc.add(const PaginationLoadRequested()),
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _paginationController.dispose();
    _selectedNotifier.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final term = _searchController.text.trim();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(AppDurations.slow, () {
      if (!mounted) return;
      context.read<BodyguardsBloc>().add(PaginationSearchChanged(term));
    });
  }

  void _toggle(BodyGuardModel guard, {bool? forceSelected}) {
    final updated = Map<String, BodyGuardModel>.from(_selectedNotifier.value);
    final shouldSelect = forceSelected ?? !updated.containsKey(guard.id);
    if (shouldSelect) {
      updated[guard.id] = guard;
    } else {
      updated.remove(guard.id);
    }
    _selectedNotifier.value = updated;
  }

  Future<void> _openFilters() async {
    final bloc = context.read<BodyguardsBloc>();
    final current = bloc.state.filters;
    final updated = await context.push<BodyguardFilters>(
      SearchBodyguardsScreen.route,
      extra: SearchBodyguardsArgs(
        initialFilters: current,
        returnResult: true,
        lockCompany: true,
      ),
    );
    if (updated == null || !mounted) return;
    final point = context.read<DeviceLocationCubit>().state.point;
    bloc.add(
      BodyguardsFiltersChanged(
        updated
            .copyWith(
              ownership: current.ownership,
              companyIds: current.companyIds,
            )
            .withCustomerOrigin(point),
      ),
    );
  }

  Future<void> _onNext() async {
    final guards = _selectedNotifier.value.values.toList();
    if (guards.isEmpty) {
      AppSnackbar.error(context.l10n.pleaseSelectAtLeastOneBodyguard);
      return;
    }
    final booked = await context.push<bool>(
      GuardBookingScreen.route,
      extra: guards,
    );
    // Booked: the whole flow is done.
    if (booked == true && mounted) context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<BodyguardsBloc, BodyguardsState>(
          listenWhen: (previous, current) =>
              previous.pagination != current.pagination,
          listener: (context, state) =>
              _paginationController.updateState(state.pagination),
        ),
        BodyguardsSaveErrorListener(),
        CustomerOriginListener(),
      ],
      child: Scaffold(
        appBar: AppAppBar.transparent(
          title: context.l10n.selectGuards,
          showBackIcon: true,
        ),
        bottomNavigationBar: _PickerBottomBar(
          selectedNotifier: _selectedNotifier,
          onNext: _onNext,
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: context.horizontalEdgeInsets + AppSpacing.sm.tPadding,
                child: AppTextField.search(
                  controller: _searchController,
                  size: AppInputSize.small,
                  decoration: InputDecoration(
                    hintText: context.l10n.searchByNameOrServiceArea,
                    suffixIcon: _FilterButton(onTap: _openFilters),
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
              ),
              Expanded(
                child: AppPagination<BodyGuardModel>.list(
                  controller: _paginationController,
                  padding:
                      context.horizontalEdgeInsets + AppSpacing.md.yPadding,
                  initialLoaderBuilder: (_) =>
                      const BodyGuardListSkeleton(itemCount: 4),
                  separatorBuilder: (context, index) => AppSpacing.md.h,
                  errorBuilder: (context, errorMessage) => AppStateView.error(
                    message: errorMessage ?? context.l10n.somethingWentWrong,
                    onAction: () => context.read<BodyguardsBloc>().add(
                      const PaginationLoadRequested(),
                    ),
                  ),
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
                  itemBuilder: (context, guard, index) =>
                      ValueListenableBuilder<Map<String, BodyGuardModel>>(
                        valueListenable: _selectedNotifier,
                        builder: (context, selected, _) => BodyGuardCard(
                          bodyguard: guard,
                          role: UserRole.customer,
                          distanceOrigin: context
                              .read<BodyguardsBloc>()
                              .state
                              .filters
                              .area
                              ?.point,
                          isSelected: selected.containsKey(guard.id),
                          onSelectedChanged: (value) =>
                              _toggle(guard, forceSelected: value),
                        ),
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The filter icon in the search field, dotted while filters are applied.
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasFilters = context.select<BodyguardsBloc, bool>(
      (bloc) => bloc.state.filters.hasUserFilters(ignoreCompany: true),
    );
    return Padding(
      padding: AppSpacing.sm.allPadding,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          QuickContainer(
            onTap: onTap,
            w: AppSizes.buttonSm,
            h: AppSizes.buttonSm,
            radius: AppRadius.md,
            color: context.colors.primary.withValues(alpha: 0.12),
            border: Border.all(
              color: context.colors.primary.withValues(alpha: 0.35),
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
              child: QuickContainer(
                shape: QuickContainerShape.circle,
                w: AppSpacing.sm,
                h: AppSpacing.sm,
                color: context.colors.primary,
              ),
            ),
        ],
      ),
    );
  }
}

class _PickerBottomBar extends StatelessWidget {
  const _PickerBottomBar({
    required this.selectedNotifier,
    required this.onNext,
  });

  final ValueNotifier<Map<String, BodyGuardModel>> selectedNotifier;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      color: context.colors.surfaceContainer,
      borderColor: context.colors.outlineVariant,
      borderWidth: 0.5,
      child: SafeArea(
        top: false,
        child: Padding(
          padding:
              context.horizontalEdgeInsets +
              const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.md),
          child: ValueListenableBuilder<Map<String, BodyGuardModel>>(
            valueListenable: selectedNotifier,
            builder: (context, selected, _) => Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.guardsSelectedCount(selected.length),
                    style: context.textTheme.titleSmall?.semiBold().colour(
                      selected.isEmpty
                          ? context.colors.onSurfaceVariant
                          : context.colors.primary,
                    ),
                  ),
                ),
                AppSpacing.md.w,
                SizedBox(
                  width: 38.wPercent(context),
                  child: AppButton(
                    text: context.l10n.next,
                    type: ButtonType.primary,
                    trailing: Icon(
                      Icons.arrow_forward_rounded,
                      size: AppSizes.iconSm,
                      color: context.colors.onPrimary,
                    ),
                    onPressed: onNext,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
