import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../../shared/widgets/misc/skeleton_effect.dart';
import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/state/api_state.dart';
import '/features/settings/bloc/admin_settings_cubit.dart';
import '/features/auth/bloc/auth_bloc.dart';
import '/features/auth/data/enums/user_role.enum.dart';
import '/shared/bloc/pagination/paginated_bloc.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '../../bloc/transactions/transactions_bloc.dart';
import '../../bloc/wallet_balance/wallet_balance_cubit.dart';
import '../../bloc/withdrawals/withdrawal_request_cubit.dart';
import '../../data/enums/transaction_status.enum.dart';
import '../../data/fixtures/payments.fixtures.dart';
import '../../data/models/transaction.model.dart';
import '../widgets/transaction_card.dart';
import '../widgets/wallet_balance_card.dart';
import 'my_bank_details.screen.dart';
import '../widgets/sheets/withdraw_money_sheet.dart';

/// Screen displaying user's digital wallet, balance card, and paginated
/// transaction history.
class MyWalletScreen extends StatelessWidget {
  static const route = '/my-wallet';

  const MyWalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isCustomer =
        context.select((AuthBloc bloc) => bloc.state.user?.role) ==
        UserRole.customer;

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              sl<TransactionsBloc>()..add(const PaginationLoadRequested()),
        ),
        BlocProvider(create: (_) => sl<WithdrawalRequestCubit>()),
        BlocProvider(
          create: (_) {
            final cubit = sl<WalletBalanceCubit>();
            if (!isCustomer) cubit.load();
            return cubit;
          },
        ),
      ],
      child: const _MyWalletView(),
    );
  }
}

class _MyWalletView extends StatefulWidget {
  const _MyWalletView();

  @override
  State<_MyWalletView> createState() => _MyWalletViewState();
}

class _MyWalletViewState extends State<_MyWalletView> {
  late final PaginationController<TransactionModel> _paginationController;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    final bloc = context.read<TransactionsBloc>();
    _paginationController = PaginationController<TransactionModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async {
        bloc.add(const PaginationLoadRequested());
        final isCustomer =
            context.read<AuthBloc>().state.user?.role == UserRole.customer;
        if (!isCustomer) {
          await context.read<WalletBalanceCubit>().load();
        }
      },
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _paginationController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final term = _searchController.text.trim();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(AppDurations.slow, () {
      if (!mounted) return;
      context.read<TransactionsBloc>().add(PaginationSearchChanged(term));
    });
  }

  void _warn(String title, String message) => AppSnackbar.show(
    context: context,
    type: SnackbarType.warning,
    title: title,
    message: message,
    useOverlay: true,
  );

  Future<void> _handleWithdraw(double balance, double minimum) async {
    // A request already waiting for the admin comes first.
    final hasPending = await context
        .read<WithdrawalRequestCubit>()
        .hasPending();
    if (!mounted) return;
    if (hasPending) {
      _warn(context.l10n.withdraw, context.l10n.withdrawalPendingNotice);
      return;
    }
    if (balance <= 0 || balance < minimum) {
      _warn(
        context.l10n.withdraw,
        context.l10n.withdrawalBelowMinimum(minimum.toUsd),
      );
      return;
    }

    final submitted = await WithdrawMoneySheet.show(context, balance: balance);
    if (submitted != true || !mounted) return;
    // The new pending withdrawal shows in the list.
    context.read<TransactionsBloc>().add(const PaginationLoadRequested());
    await context.read<WalletBalanceCubit>().load();
  }

  void _handleAddBankAccount() {
    context.push(MyBankDetailsScreen.route);
  }

  void _selectDateRange(DateTime? fromDate, DateTime? toDate) {
    final bloc = context.read<TransactionsBloc>();
    final current = bloc.state.filters;
    bloc.add(
      TransactionFiltersChanged(
        current.copyWith(
          fromDate: fromDate,
          clearFromDate: fromDate == null,
          toDate: toDate,
          clearToDate: toDate == null,
        ),
      ),
    );
  }

  Future<void> _pickCustomDateRange(
    DateTime? currentFrom,
    DateTime? currentTo,
  ) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: now,
      initialDateRange: currentFrom != null && currentTo != null
          ? DateTimeRange(start: currentFrom, end: currentTo)
          : null,
    );
    if (picked == null || !mounted) return;
    final start = DateTime(
      picked.start.year,
      picked.start.month,
      picked.start.day,
    );
    final end = DateTime(
      picked.end.year,
      picked.end.month,
      picked.end.day,
      23,
      59,
      59,
      999,
    );
    _selectDateRange(start, end);
  }

  void _selectPresetDays(int days) {
    final now = DateTime.now();
    final start = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: days - 1));
    final end = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    _selectDateRange(start, end);
  }

  void _selectStatus(TransactionStatus? status) {
    final bloc = context.read<TransactionsBloc>();
    final current = bloc.state.filters;
    if (current.status == status) return;
    bloc.add(
      TransactionFiltersChanged(
        current.copyWith(status: status, clearStatus: status == null),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isCustomer =
        context.select((AuthBloc bloc) => bloc.state.user?.role) ==
        UserRole.customer;

    return BlocListener<TransactionsBloc, TransactionsState>(
      listenWhen: (prev, curr) => prev.pagination != curr.pagination,
      listener: (context, state) {
        _paginationController.updateState(state.pagination);
      },
      child: Scaffold(
        appBar: AppAppBar.transparent(
          title: isCustomer
              ? context.l10n.transactionHistory
              : context.l10n.myWalletTitle,
          showBackIcon: true,
          fontSize: 14,
        ),
        body: SafeArea(
          child: AppPagination<TransactionModel>.list(
            controller: _paginationController,
            header: _buildHeader(context),
            initialLoaderBuilder: (_) => _buildSkeletonLoader(),
            separatorBuilder: (_, _) => AppSpacing.md.h,
            itemBuilder: (context, transaction, index) {
              // The header has its own side padding, so each card carries its own.
              return Padding(
                padding: context.horizontalEdgeInsets,
                child: TransactionCard.card(transaction: transaction),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSkeletonLoader() {
    final placeholders = transactionFixtures.take(6).toList();
    return Skeletonizer(
      enabled: true,
      effect: SkeletonEffect.adaptiveShimmer(context),

      child: Padding(
        padding: context.horizontalEdgeInsets,
        child: Column(
          children: [
            for (var i = 0; i < placeholders.length; i++) ...[
              if (i > 0) AppSpacing.md.h,
              TransactionCard.card(transaction: placeholders[i]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final isCustomer =
        context.select((AuthBloc bloc) => bloc.state.user?.role) ==
        UserRole.customer;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppSpacing.md.h,

        // Upper Balance Card with luxury SVG background (guards/companies only)
        if (!isCustomer) ...[
          BlocBuilder<WalletBalanceCubit, ApiState<double>>(
            builder: (context, state) {
              final balance = state.dataOrNull ?? 0.0;
              final minimum = context.select(
                (AdminSettingsCubit cubit) => cubit.settings.minWithdrawAmount,
              );
              return WalletBalanceCard(
                balance: balance,
                onWithdraw: () => _handleWithdraw(balance, minimum),
                onAddBankAccount: _handleAddBankAccount,
              );
            },
          ),
          AppSpacing.lg.h,
        ],

        // Transaction History Header + Status PopupMenu Filter
        Padding(
          padding: context.horizontalEdgeInsets,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                context.l10n.transactionHistory,
                style: context.textTheme.titleLarge,
              ),
              BlocBuilder<TransactionsBloc, TransactionsState>(
                buildWhen: (prev, curr) =>
                    prev.filters.status != curr.filters.status,
                builder: (context, state) {
                  return _StatusPopupFilter(
                    selectedStatus: state.filters.status,
                    onSelected: _selectStatus,
                  );
                },
              ),
            ],
          ),
        ),
        AppSpacing.md.h,

        // Search input (ID, title, gateway, or amount)
        Padding(
          padding: context.horizontalEdgeInsets,
          child: AppTextField.search(
            controller: _searchController,
            size: AppInputSize.small,
            decoration: InputDecoration(
              hintText: context.l10n.searchTransactions,
            ),
          ),
        ),
        AppSpacing.md.h,

        // Date range filter pills
        BlocBuilder<TransactionsBloc, TransactionsState>(
          buildWhen: (prev, curr) =>
              prev.filters.fromDate != curr.filters.fromDate ||
              prev.filters.toDate != curr.filters.toDate,
          builder: (context, state) {
            final from = state.filters.fromDate;
            final to = state.filters.toDate;
            final isAll = from == null && to == null;
            final now = DateTime.now();
            final todayStart = DateTime(now.year, now.month, now.day);
            final is7Days =
                from != null &&
                to != null &&
                todayStart
                        .difference(DateTime(from.year, from.month, from.day))
                        .inDays ==
                    6;
            final is30Days =
                from != null &&
                to != null &&
                todayStart
                        .difference(DateTime(from.year, from.month, from.day))
                        .inDays ==
                    29;
            final isCustom = !isAll && !is7Days && !is30Days;
            final customLabel = isCustom && from != null && to != null
                ? '${from.shortDayMonth} – ${to.shortDayMonth}'
                : context.l10n.dateRange;

            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: context.horizontalEdgeInsets,
              child: Row(
                children: [
                  _buildFilterPill(
                    context,
                    label: context.l10n.allTab,
                    isSelected: isAll,
                    onTap: () => _selectDateRange(null, null),
                  ),
                  AppSpacing.sm.w,
                  _buildFilterPill(
                    context,
                    label: context.l10n.last7Days,
                    isSelected: is7Days,
                    onTap: () => _selectPresetDays(7),
                  ),
                  AppSpacing.sm.w,
                  _buildFilterPill(
                    context,
                    label: context.l10n.last30Days,
                    isSelected: is30Days,
                    onTap: () => _selectPresetDays(30),
                  ),
                  AppSpacing.sm.w,
                  _buildFilterPill(
                    context,
                    label: customLabel,
                    isSelected: isCustom,
                    onTap: () => _pickCustomDateRange(from, to),
                  ),
                ],
              ),
            );
          },
        ),
        AppSpacing.lg.h,
      ],
    );
  }

  Widget _buildFilterPill(
    BuildContext context, {
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: QuickContainer(
        px: AppSpacing.md,
        py: AppSpacing.xs + 2,
        radius: AppRadius.full,
        color: isSelected
            ? context.colors.onSurface
            : context.colors.surfaceContainer,
        border: Border.all(
          color: isSelected
              ? context.colors.onSurface
              : context.colors.outline.withValues(alpha: 0.25),
          width: 1,
        ),
        child: Text(
          label,
          style: context.textTheme.labelMedium?.semiBold().colour(
            isSelected
                ? context.colors.onPrimary
                : context.colors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// PopupMenu filter for [TransactionStatus] replacing the sort-by pill.
class _StatusPopupFilter extends StatelessWidget {
  const _StatusPopupFilter({
    required this.selectedStatus,
    required this.onSelected,
  });

  final TransactionStatus? selectedStatus;
  final ValueChanged<TransactionStatus?> onSelected;

  static const _clearSentinel = '_all_statuses';

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<Object>(
      color: context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      onSelected: (value) {
        if (value == _clearSentinel) {
          onSelected(null);
        } else if (value is TransactionStatus) {
          onSelected(value);
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<Object>(
          value: _clearSentinel,
          child: Text(
            'All',
            style: context.textTheme.bodyMedium?.copyWith(
              fontWeight: selectedStatus == null
                  ? FontWeight.w600
                  : FontWeight.normal,
            ),
          ),
        ),
        for (final status in TransactionStatus.values)
          PopupMenuItem<Object>(
            value: status,
            child: Text(
              status.label,
              style: context.textTheme.bodyMedium?.copyWith(
                fontWeight: selectedStatus == status
                    ? FontWeight.w600
                    : FontWeight.normal,
              ),
            ),
          ),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'Status',
            style: context.textTheme.bodySmall?.colour(
              context.colors.onSurfaceVariant.withValues(alpha: 0.6),
            ),
          ),
          AppSpacing.sm.w,
          QuickContainer(
            borderRadius: AppRadius.sm.toBorderRadius,
            radius: AppRadius.sm,
            color: context.colors.onSurface,
            px: AppSpacing.smd,
            py: AppSpacing.xs,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  selectedStatus?.label ?? 'All',
                  style: context.textTheme.labelMedium?.semiBold().colour(
                    context.colors.onPrimary,
                  ),
                ),
                AppSpacing.xs.w,
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: AppSizes.iconSm,
                  color: context.colors.outline,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
