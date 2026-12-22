import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/state/api_state.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_sheet.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '../../../bloc/bank_accounts/bank_accounts_bloc.dart';
import '../../../bloc/withdrawals/withdrawal_request_cubit.dart';
import '../../../data/models/user_bank_account.model.dart';
import '../../screens/my_bank_details.screen.dart';

/// Modal bottom sheet to withdraw the whole wallet balance into a saved bank
/// account. The amount is the full balance and cannot be changed.
///
/// Completes with `true` when a request was submitted.
class WithdrawMoneySheet extends StatelessWidget {
  /// Total available balance in the wallet.
  final double balance;

  const WithdrawMoneySheet({super.key, required this.balance});

  /// Presents the [WithdrawMoneySheet] using the standardized [AppSheet].
  static Future<bool?> show(BuildContext context, {required double balance}) {
    return AppSheet.show<bool>(
      context: context,
      title: context.l10n.withdraw,
      subtitle: context.l10n.transferFundsDirectlyToYourVerified,
      action: AppSheetHeaderAction.close,
      showHandle: true,
      showHeader: true,
      child: WithdrawMoneySheet(balance: balance),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) =>
              sl<BankAccountsBloc>()..add(const BankAccountsStarted()),
        ),
        BlocProvider(create: (_) => sl<WithdrawalRequestCubit>()),
      ],
      child: _WithdrawMoneyView(balance: balance),
    );
  }
}

class _WithdrawMoneyView extends StatefulWidget {
  final double balance;

  const _WithdrawMoneyView({required this.balance});

  @override
  State<_WithdrawMoneyView> createState() => _WithdrawMoneyViewState();
}

class _WithdrawMoneyViewState extends State<_WithdrawMoneyView> {
  UserBankAccountModel? _selectedAccount;

  void _handleSubmit() {
    final account = _selectedAccount;
    if (account == null) {
      AppSnackbar.show(
        context: context,
        type: SnackbarType.warning,
        title: context.l10n.bankAccountRequired,
        message: context.l10n.withdrawBankAccountRequired,
        useOverlay: true,
      );
      return;
    }
    context.read<WithdrawalRequestCubit>().submit(account.id);
  }

  void _onRequestState(BuildContext context, ApiState<String> state) {
    switch (state) {
      case ApiSuccess():
        AppSnackbar.show(
          context: context,
          type: SnackbarType.success,
          title: context.l10n.withdrawalSubmitted,
          message: context.l10n.withdrawalSubmittedMessage,
          useOverlay: true,
        );
        context.pop(true);
      case ApiFailure(:final error, :final message):
        AppSnackbar.show(
          context: context,
          type: SnackbarType.error,
          title: context.l10n.withdraw,
          message: context.apiErrorText(error, fallback: message),
          useOverlay: true,
        );
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<BankAccountsBloc, BankAccountsState>(
          listenWhen: (previous, current) =>
              previous.accounts != current.accounts,
          listener: (context, state) {
            if (_selectedAccount == null ||
                !state.accounts.any((a) => a.id == _selectedAccount!.id)) {
              setState(() => _selectedAccount = state.accounts.firstOrNull);
            }
          },
        ),
        BlocListener<WithdrawalRequestCubit, ApiState<String>>(
          listener: _onRequestState,
        ),
      ],
      child: BlocBuilder<BankAccountsBloc, BankAccountsState>(
        builder: (context, state) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // The whole balance, shown but not editable.
              _buildBalanceCard(context),
              AppSpacing.sm.h,
              Text(
                context.l10n.withdrawalAmountLocked,
                style: context.textTheme.bodySmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
              AppSpacing.lg.h,

              _buildBankSelectionSection(context, state),
              AppSpacing.xl.h,

              BlocBuilder<WithdrawalRequestCubit, ApiState<String>>(
                builder: (context, request) => AppButton(
                  text: context.l10n.submitWithdrawalRequest,
                  size: ButtonSize.large,
                  isLoading: request.isLoading,
                  onPressed: _handleSubmit,
                ),
              ),
              AppSpacing.md.h,
            ],
          );
        },
      ),
    );
  }

  Widget _buildBalanceCard(BuildContext context) {
    return QuickContainer(
      p: AppSpacing.md,
      radius: AppRadius.md,
      color: context.colors.surfaceContainer,
      border: Border.all(
        color: context.colors.outline.withValues(alpha: 0.25),
        width: 1,
      ),
      child: Row(
        children: [
          QuickContainer(
            w: 42,
            h: 42,
            shape: QuickContainerShape.circle,
            color: context.colors.primary.withValues(alpha: 0.15),
            alignment: Alignment.center,
            child: Icon(
              Icons.account_balance_wallet_rounded,
              color: context.colors.primary,
              size: AppSizes.iconMd,
            ),
          ),
          AppSpacing.md.w,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.l10n.withdrawAmount,
                  style: context.textTheme.labelMedium?.colour(
                    context.colors.onSurfaceVariant.withValues(alpha: 0.7),
                  ),
                ),
                Text(
                  '${widget.balance.toUsd} USD',
                  style: context.textTheme.titleLarge?.bold().colour(
                    context.colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
          QuickContainer(
            px: AppSpacing.sm,
            py: AppSpacing.xs,
            radius: AppRadius.full,
            color: context.colors.successContainer.withValues(alpha: 0.4),
            child: Text(
              context.l10n.withdrawalFullBalance,
              style: context.textTheme.labelSmall?.semiBold().colour(
                context.colors.success,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBankSelectionSection(
    BuildContext context,
    BankAccountsState state,
  ) {
    final isLoadingAccounts = state.loadStatus.isLoading;
    final accounts = state.accounts;

    Future<void> openAddAccount() async {
      await context.push(MyBankDetailsScreen.route);
      if (context.mounted) {
        context.read<BankAccountsBloc>().add(const BankAccountsStarted());
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                context.l10n.selectBankAccount,
                style: context.textTheme.titleSmall?.bold(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            AppSpacing.sm.w,
            GestureDetector(
              onTap: openAddAccount,
              child: Text(
                context.l10n.addAccount,
                style: context.textTheme.labelMedium?.bold().colour(
                  context.colors.primary,
                ),
              ),
            ),
          ],
        ),
        AppSpacing.sm.h,
        if (isLoadingAccounts)
          Center(
            child: Padding(
              padding: AppSpacing.md.allPadding,
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: context.colors.primary,
                ),
              ),
            ),
          )
        else if (accounts.isEmpty)
          QuickContainer(
            p: AppSpacing.md,
            radius: AppRadius.md,
            color: context.colors.surfaceContainer,
            border: Border.all(
              color: context.colors.outline.withValues(alpha: 0.25),
              width: 1,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.account_balance_outlined,
                  color: context.colors.onSurfaceVariant,
                ),
                AppSpacing.md.w,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.noBankAccountsLinked,
                        style: context.textTheme.bodyMedium?.bold(),
                      ),
                      Text(
                        context.l10n.addABankAccountToReceive,
                        style: context.textTheme.bodySmall?.colour(
                          context.colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                AppButton(
                  text: context.l10n.add,
                  size: ButtonSize.small,
                  isFlexible: true,
                  onPressed: openAddAccount,
                ),
              ],
            ),
          )
        else
          Column(
            children: accounts.map((account) {
              final isSelected = _selectedAccount?.id == account.id;
              final maskedNumber = account.accountNumber.length > 4
                  ? '•••• •••• •••• ${account.accountNumber.substring(account.accountNumber.length - 4)}'
                  : account.accountNumber;

              return Padding(
                padding: AppSpacing.xs.bPadding,
                child: QuickContainer(
                  onTap: () {
                    setState(() => _selectedAccount = account);
                  },
                  p: AppSpacing.md,
                  radius: AppRadius.md,
                  color: context.colors.surfaceContainer,
                  border: Border.all(
                    color: isSelected
                        ? context.colors.primary
                        : context.colors.outline.withValues(alpha: 0.2),
                    width: isSelected ? 1.5 : 1,
                  ),
                  child: Row(
                    children: [
                      QuickContainer(
                        w: 36,
                        h: 36,
                        shape: QuickContainerShape.circle,
                        color: isSelected
                            ? context.colors.primary.withValues(alpha: 0.15)
                            : context.colors.surfaceContainerHigh,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.account_balance_rounded,
                          color: isSelected
                              ? context.colors.primary
                              : context.colors.onSurfaceVariant,
                          size: AppSizes.iconSm,
                        ),
                      ),
                      AppSpacing.md.w,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              account.bankName,
                              style: context.textTheme.titleSmall?.bold(),
                            ),
                            AppSpacing.xs.h,
                            Text(
                              '$maskedNumber • ${account.accountHolder}',
                              style: context.textTheme.bodySmall?.colour(
                                context.colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        isSelected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: isSelected
                            ? context.colors.primary
                            : context.colors.outline,
                        size: AppSizes.iconMd,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}
