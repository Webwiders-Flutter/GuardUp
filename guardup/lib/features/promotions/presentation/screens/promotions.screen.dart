import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/auth/auth.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/navigation/app_tab_bar.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../bloc/ad_creation/ad_creation_cubit.dart';
import '../../bloc/promotions/promotions_bloc.dart';
import '../../data/enums/promotion_tab.enum.dart';
import '../../data/models/promotion.model.dart';
import '../widgets/promotion_card.widget.dart';
import 'promotion_form.screen.dart';

/// A company's own ads, with a button to create one while it has no unexpired
/// ad.
class PromotionsScreen extends StatelessWidget {
  static const route = '/promotions';

  const PromotionsScreen({super.key, this.initialTab = PromotionTab.current});

  /// Tab shown on opening (an ad notification points at one).
  final PromotionTab initialTab;

  @override
  Widget build(BuildContext context) {
    final companyId = context.read<AuthBloc>().state.user?.company?.id;
    // Without a company id the list would not be limited to this company.
    if (companyId == null) {
      return Scaffold(
        appBar: AppAppBar.transparent(title: context.l10n.myAds),
        body: const AppStateView.error(),
      );
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              sl<PromotionsBloc>(param1: companyId, param2: initialTab)
                ..add(const PaginationLoadRequested()),
        ),
        BlocProvider(
          create: (_) => sl<AdCreationCubit>(param1: companyId)..check(),
        ),
      ],
      child: const _PromotionsView(),
    );
  }
}

class _PromotionsView extends StatefulWidget {
  const _PromotionsView();

  @override
  State<_PromotionsView> createState() => _PromotionsViewState();
}

class _PromotionsViewState extends State<_PromotionsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final PaginationController<PromotionModel> _paginationController;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<PromotionsBloc>();
    _tabController = TabController(
      length: PromotionTab.values.length,
      initialIndex: bloc.state.filters.tab?.index ?? 0,
      vsync: this,
    )..addListener(_onTabChanged);
    _paginationController = PaginationController<PromotionModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async {
        bloc.add(const PaginationLoadRequested());
        await context.read<AdCreationCubit>().check();
      },
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _paginationController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    context.read<PromotionsBloc>().add(
      PromotionsTabChanged(PromotionTab.values[_tabController.index]),
    );
  }

  Future<void> _openForm([
    PromotionFormArgs args = const PromotionFormArgs(),
  ]) async {
    final saved = await context.push<bool>(
      PromotionFormScreen.route,
      extra: args,
    );
    if (!mounted) return;
    // Also after a failed save: the company may already have an ad by now.
    unawaited(context.read<AdCreationCubit>().check());
    if (saved != true) return;
    // A newly published ad is under "Current"; show it there.
    if (args.promotion == null &&
        _tabController.index != PromotionTab.current.index) {
      _tabController.animateTo(PromotionTab.current.index);
    } else {
      context.read<PromotionsBloc>().add(const PaginationLoadRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = context.watch<AdCreationCubit>().state.dataOrNull;

    return MultiBlocListener(
      listeners: [
        BlocListener<PromotionsBloc, PromotionsState>(
          listenWhen: (previous, current) =>
              previous.pagination != current.pagination,
          listener: (context, state) =>
              _paginationController.updateState(state.pagination),
        ),
        BlocListener<PromotionsBloc, PromotionsState>(
          listenWhen: (previous, current) =>
              previous.actionStatus != current.actionStatus,
          listener: (context, state) {
            if (state.actionStatus.isSuccess) {
              AppSnackbar.success(
                state.filters.tab == PromotionTab.current
                    ? context.l10n.adMovedToOff
                    : context.l10n.adMovedToActive,
              );
            } else if (state.actionStatus.isFailure) {
              AppSnackbar.error(
                context.apiErrorText(
                  state.actionStatus.errorOrNull,
                  fallback: state.actionStatus.errorMessageOrNull,
                ),
              );
            }
          },
        ),
      ],
      child: Scaffold(
        appBar: AppAppBar.transparent(title: context.l10n.myAds),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: context.horizontalEdgeInsets + AppSpacing.sm.yPadding,
                child: AppTabBar.pill(
                  controller: _tabController,
                  isScrollable: false,
                  tabNames: [
                    for (final tab in PromotionTab.values)
                      tab.label(context.l10n),
                  ],
                ),
              ),
              Expanded(
                child: AppPagination<PromotionModel>.list(
                  controller: _paginationController,
                  padding:
                      context.horizontalEdgeInsets + AppSpacing.md.yPadding,
                  separatorBuilder: (context, index) => AppSpacing.md.h,
                  emptyBuilder: (context) {
                    final tab = PromotionTab.values[_tabController.index];
                    return AppStateView.empty(
                      message: tab.emptyMessage(context.l10n),
                      subtitle: tab == PromotionTab.current && canCreate == true
                          ? context.l10n.noAdsYetHint
                          : null,
                      icon: Icons.campaign_outlined,
                    );
                  },
                  itemBuilder: (context, promotion, index) => PromotionCard(
                    promotion: promotion,
                    canRepost: canCreate,
                    onEdit: () =>
                        _openForm(PromotionFormArgs(promotion: promotion)),
                    onRepost: () =>
                        _openForm(PromotionFormArgs(repostOf: promotion)),
                    onToggle: () => context.read<PromotionsBloc>().add(
                      PromotionActiveToggled(promotion),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: canCreate == null
            ? null
            : _CreateAdBar(onCreate: canCreate ? _openForm : null),
      ),
    );
  }
}

/// The create button. Without [onCreate] it is disabled and says why.
class _CreateAdBar extends StatelessWidget {
  const _CreateAdBar({required this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppButton(text: context.l10n.createAd, onPressed: onCreate),
            if (onCreate == null) ...[
              AppSpacing.sm.h,
              Text(
                context.l10n.singleAdLimitNote,
                textAlign: TextAlign.center,
                style: context.textTheme.bodySmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
