import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../../../shared/widgets/misc/skeleton_effect.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/state/api_state.dart';
import '/features/auth/bloc/auth_bloc.dart';
import '/features/auth/data/enums/user_role.enum.dart';
import '/shared/bloc/pagination/paginated_bloc.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '../../bloc/transactions/transactions_bloc.dart';
import '../../bloc/wallet_balance/wallet_balance_cubit.dart';
import '../../data/enums/transaction_reference_type.enum.dart';
import '../../data/enums/transaction_status.enum.dart';
import '../../data/enums/transaction_type.enum.dart';
import '../../data/fixtures/payments.fixtures.dart';
import '../../data/models/transaction.model.dart';
import '../widgets/transaction_card.dart';
import '../widgets/wallet_balance_card.dart';
import 'my_bank_details.screen.dart';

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

  @override
  void initState() {
    super.initState();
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
    _paginationController.dispose();
    super.dispose();
  }

  void _handleWithdraw(double balance) {
    AppSnackbar.info(context.l10n.comingSoon);
  }

  void _handleAddBankAccount() {
    context.push(MyBankDetailsScreen.route);
  }

  void _selectReferenceType(TransactionReferenceType? referenceType) {
    final bloc = context.read<TransactionsBloc>();
    final current = bloc.state.filters;
    if (current.referenceType == referenceType) return;
    bloc.add(
      TransactionFiltersChanged(
        current.copyWith(
          referenceType: referenceType,
          clearReferenceType: referenceType == null,
        ),
      ),
    );
  }

  void _selectTransactionType(TransactionType? type) {
    final bloc = context.read<TransactionsBloc>();
    final current = bloc.state.filters;
    if (current.type == type) return;
    bloc.add(
      TransactionFiltersChanged(
        current.copyWith(type: type, clearType: type == null),
      ),
    );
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
            separatorBuilder: (context, index) => Column(
              children: [
                AppSpacing.md.h,
                Divider(
                  color: context.colors.outline.withValues(alpha: 0.35),
                  height: 1,
                  thickness: 1,
                ),
                AppSpacing.md.h,
              ],
            ),
            itemBuilder: (context, transaction, index) {
              return TransactionCard(transaction: transaction);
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

      child: Column(
        children: [
          for (var i = 0; i < placeholders.length; i++) ...[
            if (i > 0) AppSpacing.md.h,
            TransactionCard(transaction: placeholders[i]),
          ],
        ],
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
              return WalletBalanceCard(
                balance: balance,
                onWithdraw: () => _handleWithdraw(balance),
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

        // Role-specific filter pills
        BlocBuilder<TransactionsBloc, TransactionsState>(
          buildWhen: (prev, curr) =>
              prev.filters.referenceType != curr.filters.referenceType ||
              prev.filters.type != curr.filters.type,
          builder: (context, state) {
            if (isCustomer) {
              final selected = state.filters.referenceType;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: context.horizontalEdgeInsets,
                child: Row(
                  children: [
                    _buildFilterPill(
                      context,
                      label: context.l10n.allTab,
                      isSelected: selected == null,
                      onTap: () => _selectReferenceType(null),
                    ),
                    for (final ref in TransactionReferenceType.values) ...[
                      AppSpacing.sm.w,
                      _buildFilterPill(
                        context,
                        label: _referenceLabel(context, ref),
                        isSelected: selected == ref,
                        onTap: () => _selectReferenceType(ref),
                      ),
                    ],
                  ],
                ),
              );
            }

            final selectedType = state.filters.type;
            return Padding(
              padding: context.horizontalEdgeInsets,
              child: Row(
                children: [
                  _buildFilterPill(
                    context,
                    label: context.l10n.allTab,
                    isSelected: selectedType == null,
                    onTap: () => _selectTransactionType(null),
                  ),
                  AppSpacing.sm.w,
                  _buildFilterPill(
                    context,
                    label: context.l10n.earnings,
                    isSelected: selectedType == TransactionType.credit,
                    onTap: () => _selectTransactionType(TransactionType.credit),
                  ),
                  AppSpacing.sm.w,
                  _buildFilterPill(
                    context,
                    label: context.l10n.withdrawals,
                    isSelected: selectedType == TransactionType.debit,
                    onTap: () => _selectTransactionType(TransactionType.debit),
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

  String _referenceLabel(BuildContext context, TransactionReferenceType type) {
    return switch (type) {
      TransactionReferenceType.booking => context.l10n.bookingTab,
      TransactionReferenceType.promotion => context.l10n.promotion,
      TransactionReferenceType.membership => context.l10n.membership,
      TransactionReferenceType.registration => context.l10n.registration,
      TransactionReferenceType.other => context.l10n.other,
    };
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
