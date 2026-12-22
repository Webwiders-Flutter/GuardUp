import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/shared/bloc/pagination/paginated_bloc.dart';
import '/shared/widgets/state/app_state_view.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '../../bloc/withdrawals/withdrawals_bloc.dart';
import '../../data/models/withdrawal_request.model.dart';
import '../widgets/withdrawal_card.dart';

/// The signed-in user's withdrawal requests, newest first.
class WithdrawalHistoryScreen extends StatelessWidget {
  static const route = '/withdrawal-history';

  const WithdrawalHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          sl<WithdrawalsBloc>()..add(const PaginationLoadRequested()),
      child: const _WithdrawalHistoryView(),
    );
  }
}

class _WithdrawalHistoryView extends StatefulWidget {
  const _WithdrawalHistoryView();

  @override
  State<_WithdrawalHistoryView> createState() => _WithdrawalHistoryViewState();
}

class _WithdrawalHistoryViewState extends State<_WithdrawalHistoryView> {
  late final PaginationController<WithdrawalRequestModel> _controller;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<WithdrawalsBloc>();
    _controller = PaginationController<WithdrawalRequestModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async => bloc.add(const PaginationLoadRequested()),
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<WithdrawalsBloc, WithdrawalsState>(
      listenWhen: (prev, curr) => prev.pagination != curr.pagination,
      listener: (context, state) => _controller.updateState(state.pagination),
      child: Scaffold(
        appBar: AppAppBar.transparent(
          title: context.l10n.withdrawalHistory,
          showBackIcon: true,
          fontSize: 14,
        ),
        body: SafeArea(
          child: AppPagination<WithdrawalRequestModel>.list(
            controller: _controller,
            padding: context.horizontalEdgeInsets + AppSpacing.md.bPadding,
            separatorBuilder: (_, _) => AppSpacing.md.h,
            emptyBuilder: (context) => AppStateView(
              message: context.l10n.noWithdrawalsYet,
              subtitle: context.l10n.noWithdrawalsYetSubtitle,
              icon: Icons.account_balance_outlined,
            ),
            itemBuilder: (context, request, _) =>
                WithdrawalCard(request: request),
          ),
        ),
      ),
    );
  }
}
