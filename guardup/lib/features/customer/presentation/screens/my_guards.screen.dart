import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/booking/booking.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/state/app_state_view.dart';
import 'bodyguards_list.screen.dart';

/// "My Guards": the bodyguards the signed-in customer saved with the heart
/// ([BodyguardFilters.myGuards], `public.saved`).
///
/// Unsaving here (or on any other screen) removes the guard from the list;
/// saving one elsewhere reloads it.
class MyGuardsScreen extends StatelessWidget {
  static const route = '/my-guards';

  const MyGuardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          sl<BodyguardsBloc>(param1: BodyguardFilters.myGuards)
            ..add(const PaginationLoadRequested()),
      child: const _MyGuardsView(),
    );
  }
}

class _MyGuardsView extends StatefulWidget {
  const _MyGuardsView();

  @override
  State<_MyGuardsView> createState() => _MyGuardsViewState();
}

class _MyGuardsViewState extends State<_MyGuardsView> {
  late final PaginationController<BodyGuardModel> _paginationController;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<BodyguardsBloc>();
    _paginationController = PaginationController<BodyGuardModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async => bloc.add(const PaginationLoadRequested()),
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );
  }

  @override
  void dispose() {
    _paginationController.dispose();
    super.dispose();
  }

  void _browseBodyguards() => context.push(BodyguardsListScreen.route);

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
      ],
      child: Scaffold(
        backgroundColor: context.colors.transparent,
        appBar: AppAppBar.transparent(
          title: context.l10n.myGuards,
          showBackIcon: true,
          alignTitle: AlignTitle.center,
          onBackTap: () => context.pop(),
        ),
        body: AppPagination<BodyGuardModel>.list(
          controller: _paginationController,
          padding: context.horizontalEdgeInsets.add(AppSpacing.xxl.bPadding),
          separatorBuilder: (context, index) => AppSpacing.md.h,
          initialLoaderBuilder: (context) =>
              const BodyGuardListSkeleton(itemCount: 4),
          emptyBuilder: (context) => AppStateView.empty(
            icon: Icons.favorite_border_rounded,
            message: context.l10n.noSavedGuardsYet,
            subtitle: context.l10n.noSavedGuardsHint,
            actionText: context.l10n.browseBodyguards,
            onAction: _browseBodyguards,
          ),
          itemBuilder: (context, guard, index) {
            return BodyGuardCard(
              bodyguard: guard,
              role: UserRole.customer,
              onTap: () => context.push(GuardDetailScreen.route, extra: guard),
              onBookNow: () =>
                  context.push(GuardBookingScreen.route, extra: guard),
              onSaveToggle: () => context.read<BodyguardsBloc>().add(
                BodyguardSaveToggled(guard),
              ),
            );
          },
        ),
      ),
    );
  }
}
