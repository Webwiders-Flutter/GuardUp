import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:guardup/core/constants/app_radius.dart';
import 'package:guardup/core/di/injection_container.dart';
import 'package:guardup/core/extensions/api_error.extension.dart';
import 'package:guardup/core/extensions/string.extension.dart';
import 'package:guardup/features/auth/auth.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/utils/validators.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../bloc/bank_accounts/bank_accounts_bloc.dart';
import '../../data/models/bank_account_request.model.dart';
import '../../data/models/user_bank_account.model.dart';

/// Screen allowing bodyguards and companies to manage their live bank account details.
class MyBankDetailsScreen extends StatelessWidget {
  static const route = '/my-bank-details';

  const MyBankDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<BankAccountsBloc>()..add(const BankAccountsStarted()),
      child: const _MyBankDetailsView(),
    );
  }
}

class _MyBankDetailsView extends StatelessWidget {
  const _MyBankDetailsView();

  Future<void> _handleDeleteAccount(
    BuildContext context,
    UserBankAccountModel account,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        title: Text(
          context.l10n.removeBankAccount,
          style: context.textTheme.titleMedium?.bold(),
        ),
        content: Text(
          context.l10n.removeBankAccountConfirm(
            account.accountNumber.length >= 4
                ? account.accountNumber.substring(
                    account.accountNumber.length - 4,
                  )
                : account.accountNumber,
          ),
          style: context.textTheme.bodyMedium?.colour(
            context.colors.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              context.l10n.cancel,
              style: TextStyle(color: context.colors.outline),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              context.l10n.remove,
              style: TextStyle(color: context.colors.error),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<BankAccountsBloc>().add(BankAccountDeleted(account.id));
    }
  }

  void _showBankAccountSheet(
    BuildContext context, {
    UserBankAccountModel? account,
  }) {
    final bloc = context.read<BankAccountsBloc>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: _BankAccountFormSheet(account: account),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BankAccountsBloc, BankAccountsState>(
      listenWhen: (previous, current) =>
          previous.actionStatus != current.actionStatus,
      listener: (context, state) {
        if (state.actionStatus.isSuccess) {
          switch (state.lastAction) {
            case BankAccountAction.add:
              AppSnackbar.success(context.l10n.bankAccountAddedSuccessfully);
            case BankAccountAction.update:
              AppSnackbar.success(context.l10n.bankAccountUpdatedSuccessfully);
            case BankAccountAction.delete:
              AppSnackbar.success(context.l10n.bankAccountRemoved);
            case BankAccountAction.setPrimary:
              AppSnackbar.success(context.l10n.primaryBankAccountUpdated);
            case BankAccountAction.none:
              break;
          }
        } else if (state.actionStatus.isFailure) {
          AppSnackbar.error(
            context.apiErrorText(
              state.actionStatus.errorOrNull,
              fallback: state.actionStatus.errorMessageOrNull,
            ),
          );
        }
      },
      builder: (context, state) {
        final isLoading = state.loadStatus.isLoading;
        final accounts = state.accounts;

        return Scaffold(
          appBar: AppAppBar.transparent(title: context.l10n.myBankDetailsTitle),
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: context.horizontalEdgeInsets,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppSpacing.xl.h,
                        if (isLoading)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xxl,
                            ),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: context.colors.primary,
                              ),
                            ),
                          )
                        else ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                context.l10n.savedBankAccount,
                                style: context.textTheme.titleMedium?.bold(),
                              ),
                              if (accounts.isNotEmpty)
                                Text(
                                  '${accounts.length} Saved',
                                  style: context.textTheme.labelSmall
                                      ?.bold()
                                      .colour(context.colors.primary),
                                ),
                            ],
                          ),
                          AppSpacing.sm.h,
                          if (accounts.isEmpty)
                            WrapperCard(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.account_balance_outlined,
                                    color: context.colors.outline,
                                    size: AppSizes.iconLg,
                                  ),
                                  AppSpacing.md.w,
                                  Expanded(
                                    child: Text(
                                      context.l10n.noBankAccountsSavedYetAdd,
                                      style: context.textTheme.bodySmall
                                          ?.colour(
                                            context.colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ...accounts.map(
                              (account) => Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.md,
                                ),
                                child: BankAccountCard(
                                  account: account,
                                  onEdit: () => _showBankAccountSheet(
                                    context,
                                    account: account,
                                  ),
                                  onDelete: () =>
                                      _handleDeleteAccount(context, account),
                                ),
                              ),
                            ),
                        ],
                        AppSpacing.lg.h,
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    context.horizontalEdgeInsets.left,
                    AppSpacing.sm,
                    context.horizontalEdgeInsets.right,
                    AppSpacing.lg,
                  ),
                  child: AppButton(
                    text: context.l10n.addNewBankAccount,
                    onPressed: () => _showBankAccountSheet(context),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class BankAccountCard extends StatelessWidget {
  final UserBankAccountModel account;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const BankAccountCard({
    super.key,
    required this.account,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return WrapperCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top row: Masked Account Number & Action Buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                account.accountNumber.masked(
                  showLast: 4,
                  type: MaskType.card,
                  maskChar: 'x',
                ),
                style: context.textTheme.titleMedium?.bold(),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Edit Button
                  GestureDetector(
                    onTap: onEdit,
                    child: QuickContainer(
                      w: AppSizes.iconMdl,
                      h: AppSizes.iconMdl,
                      shape: QuickContainerShape.circle,
                      color: context.colors.primaryContainer.withValues(
                        alpha: 0.5,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.edit_rounded,
                        size: AppSizes.iconXs,
                        color: context.colors.primary,
                      ),
                    ),
                  ),
                  AppSpacing.xs.w,

                  // Delete Button
                  GestureDetector(
                    onTap: onDelete,
                    child: QuickContainer(
                      w: AppSizes.iconMdl,
                      h: AppSizes.iconMdl,
                      shape: QuickContainerShape.circle,
                      color: context.colors.errorContainer.withValues(
                        alpha: 0.3,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: AppSizes.iconXs,
                        color: context.colors.error,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          AppSpacing.sm.h,

          // Details row: Bank info & Account holder
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.bankName,
                      style: context.textTheme.bodySmall?.colour(
                        context.colors.onSurfaceVariant,
                      ),
                    ),
                    AppSpacing.xxs.h,
                    Text(
                      '${context.l10n.ifscCode}: ${account.ifscCode}',
                      style: context.textTheme.bodySmall?.colour(
                        context.colors.onSurfaceVariant,
                      ),
                    ),
                    AppSpacing.xxs.h,
                    Text(
                      '${context.l10n.branchAddress}: ${account.branchAddress ?? account.branch}',
                      style: context.textTheme.bodySmall?.colour(
                        context.colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                account.accountHolder,
                style: context.textTheme.bodyMedium?.semiBold(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Modal bottom sheet for adding or editing a bank account.
class _BankAccountFormSheet extends StatefulWidget {
  final UserBankAccountModel? account;

  const _BankAccountFormSheet({this.account});

  @override
  State<_BankAccountFormSheet> createState() => _BankAccountFormSheetState();
}

class _BankAccountFormSheetState extends State<_BankAccountFormSheet> {
  final _sheetFormKey = GlobalKey<FormState>();

  late final TextEditingController _accountNumberController;
  late final TextEditingController _accountHolderController;
  late final TextEditingController _bankNameController;
  late final TextEditingController _branchController;
  late final TextEditingController _ifscCodeController;

  bool get _isEditing => widget.account != null;

  @override
  void initState() {
    super.initState();
    final account = widget.account;
    final defaultHolder = () {
      final name = context.read<AuthBloc>().state.user?.name ?? '';
      return name.isNotEmpty && name != 'User' ? name : '';
    }();

    _accountNumberController = TextEditingController(
      text: account?.accountNumber ?? '',
    );
    _accountHolderController = TextEditingController(
      text: account?.accountHolder ?? defaultHolder,
    );
    _bankNameController = TextEditingController(text: account?.bankName ?? '');
    _branchController = TextEditingController(text: account?.branch ?? '');
    _ifscCodeController = TextEditingController(text: account?.ifscCode ?? '');
  }

  @override
  void dispose() {
    _accountNumberController.dispose();
    _accountHolderController.dispose();
    _bankNameController.dispose();
    _branchController.dispose();
    _ifscCodeController.dispose();
    super.dispose();
  }

  void _handleSubmit(bool isSaving) {
    if (!(_sheetFormKey.currentState?.validate() ?? false)) return;
    if (isSaving) return;

    final request = BankAccountRequest(
      accountNumber: _accountNumberController.text.trim(),
      accountHolder: _accountHolderController.text.trim(),
      bankName: _bankNameController.text.trim(),
      branch: _branchController.text.trim(),
      ifscCode: _ifscCodeController.text.trim().toUpperCase(),
      branchAddress: _branchController.text.trim(),
      isPrimary: widget.account?.isPrimary ?? false,
    );

    final bloc = context.read<BankAccountsBloc>();
    if (_isEditing) {
      bloc.add(BankAccountUpdated(widget.account!.id, request));
    } else {
      bloc.add(BankAccountAdded(request));
    }
  }

  @override
  Widget build(BuildContext context) {
    final targetAction = _isEditing
        ? BankAccountAction.update
        : BankAccountAction.add;

    return BlocConsumer<BankAccountsBloc, BankAccountsState>(
      listenWhen: (previous, current) =>
          previous.actionStatus != current.actionStatus &&
          current.lastAction == targetAction &&
          current.actionStatus.isSuccess,
      listener: (context, state) {
        Navigator.pop(context);
      },
      builder: (context, state) {
        final isSaving =
            state.actionStatus.isLoading && state.lastAction == targetAction;

        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            top: AppSpacing.lg,
            bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.lg,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: _sheetFormKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: context.colors.outlineVariant,
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                    ),
                  ),
                  AppSpacing.md.h,
                  Text(
                    _isEditing
                        ? context.l10n.editBankAccount
                        : context.l10n.addNewBankAccount,
                    style: context.textTheme.titleMedium?.bold().colour(
                      context.colors.onSurface,
                    ),
                  ),
                  AppSpacing.xs.h,
                  Text(
                    context.l10n.updateYourAccountCredentialsForWithdrawals,
                    style: context.textTheme.bodySmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                  AppSpacing.lg.h,

                  AppTextField(
                    controller: _accountNumberController,
                    decoration: InputDecoration(
                      hintText: context.l10n.accountNumber,
                    ),
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    validator: (value) => Validators.required(context, value),
                  ),
                  AppSpacing.md.h,

                  AppTextField(
                    controller: _accountHolderController,
                    decoration: InputDecoration(
                      hintText: context.l10n.accountHolder,
                    ),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: (value) => Validators.required(context, value),
                  ),
                  AppSpacing.md.h,

                  AppTextField(
                    controller: _bankNameController,
                    decoration: InputDecoration(
                      hintText: context.l10n.bankName,
                    ),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: (value) => Validators.required(context, value),
                  ),
                  AppSpacing.md.h,

                  AppTextField(
                    controller: _branchController,
                    decoration: InputDecoration(hintText: context.l10n.branch),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    validator: (value) => Validators.required(context, value),
                  ),
                  AppSpacing.md.h,

                  AppTextField(
                    controller: _ifscCodeController,
                    decoration: InputDecoration(
                      hintText: context.l10n.ifscCode,
                    ),
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    validator: (value) => Validators.ifsc(context, value),
                  ),
                  AppSpacing.xl.h,

                  AppButton(
                    text: _isEditing
                        ? (isSaving
                              ? context.l10n.saving
                              : context.l10n.saveChanges)
                        : (isSaving ? context.l10n.adding : context.l10n.add),
                    isLoading: isSaving,
                    onPressed: isSaving ? null : () => _handleSubmit(isSaving),
                  ),
                  AppSpacing.sm.h,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
