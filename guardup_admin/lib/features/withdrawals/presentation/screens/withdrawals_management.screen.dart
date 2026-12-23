import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_spacing.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/shared/states/pagination.state.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/misc/app_show_more_text.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '/shared/widgets/table/table_models.dart';
import '../../data/enums/withdrawal_status.enum.dart';
import '../../data/models/withdrawal_filters.model.dart';
import '../../data/models/withdrawal_request.model.dart';
import '../../di/withdrawal.providers.dart';
import '../controllers/withdrawal.controller.dart';
import '../models/withdrawal.filter_chips.dart';

/// Withdrawal requests of guards and companies: pending, completed and
/// rejected, with accept / reject for staff who may update them.
class WithdrawalsManagementScreen extends ConsumerStatefulWidget {
  /// Route path of this screen.
  static const route = '/withdrawals';

  /// Query parameter holding the status chip to preselect (`?status=pending`).
  static const statusQueryParam = 'status';

  /// Location of the listing with [status]'s filter chip selected.
  static String location(WithdrawalStatus? status) => status == null
      ? route
      : Uri(
          path: route,
          queryParameters: {statusQueryParam: status.apiValue},
        ).toString();

  const WithdrawalsManagementScreen({super.key, this.initialStatus});

  /// Status chip selected when the screen is opened (null = All).
  final WithdrawalStatus? initialStatus;

  @override
  ConsumerState<WithdrawalsManagementScreen> createState() =>
      _WithdrawalsManagementScreenState();
}

class _WithdrawalsManagementScreenState
    extends ConsumerState<WithdrawalsManagementScreen> {
  late final TextEditingController _searchController;
  late final ValueNotifier<WithdrawalListKey> _listKeyNotifier;

  WithdrawalController get _controller =>
      ref.read(withdrawalControllerProvider(_listKeyNotifier.value).notifier);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _listKeyNotifier = ValueNotifier<WithdrawalListKey>((
      status: widget.initialStatus,
    ));
  }

  /// The shell keeps this screen alive: a new navigation only changes
  /// [WithdrawalsManagementScreen.initialStatus].
  @override
  void didUpdateWidget(covariant WithdrawalsManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialStatus != widget.initialStatus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showList((status: widget.initialStatus));
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _listKeyNotifier.dispose();
    super.dispose();
  }

  /// Switches to the listing [key], reloading it with the current search.
  void _showList(WithdrawalListKey key) {
    _listKeyNotifier.value = key;
    ref
        .read(withdrawalControllerProvider(key).notifier)
        .getPaginatedRecords(
          forceRefresh: true,
          search: _searchController.text,
        );
  }

  String _errorText(Object error, String fallback) =>
      error is ApiException ? error.message : fallback;

  Future<void> _accept(WithdrawalRequest request) async {
    final result = await AppPopup.showWarning(
      context,
      title: 'Accept withdrawal',
      message:
          'Mark ${request.amount.toUsdAmount} for ${request.user.name} as '
          'completed? Pay it to the bank account shown. The amount is '
          'deducted from their wallet now.',
      confirmLabel: 'Accept',
    );
    if (result?.action != PopupAction.confirm || !mounted) return;

    final error = await _controller.accept(request.id);
    if (!mounted) return;
    if (error != null) {
      AppSnackbar.error(_errorText(error, 'Failed to accept the withdrawal'));
    } else {
      AppSnackbar.success('Withdrawal accepted');
    }
  }

  Future<void> _reject(WithdrawalRequest request) async {
    final result = await AppPopup.showRejectWithReason(
      context,
      title: 'Reject withdrawal',
      message:
          "${request.user.name}'s wallet is not changed. The reason is "
          'shown to them.',
      confirmLabel: 'Reject',
      hintText: 'Why is this withdrawal being rejected?',
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm || reason == null || !mounted) {
      return;
    }

    final error = await _controller.reject(request.id, reason);
    if (!mounted) return;
    if (error != null) {
      AppSnackbar.error(_errorText(error, 'Failed to reject the withdrawal'));
    } else {
      AppSnackbar.success('Withdrawal rejected');
    }
  }

  List<TableColumn<WithdrawalRequest>> _columns(
    PaginationState<WithdrawalRequest> paginationState,
  ) {
    final colors = context.colors;
    final canUpdate = ref.can(
      PermissionResource.withdrawals,
      PermissionAction.update,
    );
    return [
      TableColumn<WithdrawalRequest>(
        title: '#',
        width: AppSpacing.xxxl + AppSpacing.lg,
        alignment: Alignment.center,
        cellBuilder: (item, index) => Text(
          (paginationState.pageSize * (paginationState.page - 1) + index + 1)
              .toString(),
          style: context.textTheme.bodyMedium
              ?.decreaseSize(1)
              .medium()
              .colour(colors.onSurfaceSecondary),
          textAlign: TextAlign.center,
        ),
      ),
      TableColumn<WithdrawalRequest>(
        title: 'Request',
        width: AppSpacing.xxxl * 4,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.requestNumber,
              style: context.textTheme.bodyMedium?.decreaseSize(1).semiBold(),
            ),
            Text(
              item.id.substring(0, 8),
              style: context.textTheme.bodySmall?.colour(
                colors.onSurfaceSecondary,
              ),
            ),
          ],
        ),
      ),
      TableColumn<WithdrawalRequest>(
        title: 'User',
        width: AppSpacing.xxxl * 6,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              item.user.name,
              style: context.textTheme.bodyMedium?.decreaseSize(1).semiBold(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${item.user.role.label(context.l10n)} • ${item.user.email ?? ''}',
              style: context.textTheme.bodySmall?.colour(
                colors.onSurfaceSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      TableColumn<WithdrawalRequest>(
        title: 'Amount',
        width: AppSpacing.xxxl * 3,
        alignment: Alignment.center,
        cellBuilder: (item, index) => Text(
          item.amount.toUsdAmount,
          style: context.textTheme.bodyMedium?.semiBold(),
        ),
      ),
      TableColumn<WithdrawalRequest>(
        title: 'Bank account',
        flex: 2,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => _BankDetails(request: item),
      ),
      TableColumn<WithdrawalRequest>(
        title: 'Requested',
        width: AppSpacing.xxxl * 5,
        alignment: Alignment.center,
        cellBuilder: (item, index) => Text(
          item.createdAt.fullDateTime,
          style: context.textTheme.bodySmall?.colour(colors.onSurfaceSecondary),
          textAlign: TextAlign.center,
        ),
      ),
      TableColumn<WithdrawalRequest>(
        title: 'Processed',
        width: AppSpacing.xxxl * 5,
        alignment: Alignment.center,
        cellBuilder: (item, index) => Text(
          item.processedAt?.fullDateTime ?? '—',
          style: context.textTheme.bodySmall?.colour(colors.onSurfaceSecondary),
          textAlign: TextAlign.center,
        ),
      ),
      TableColumn<WithdrawalRequest>(
        title: 'Status',
        width: AppSpacing.xxxl * 5,
        alignment: Alignment.center,
        cellBuilder: (item, index) {
          final reason = item.rejectionReason?.trim() ?? '';
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppChip(
                color: item.status.color(context),
                icon: item.status.icon,
                title: item.status.label,
                size: AppChipSize.normal,
              ),
              if (reason.isNotEmpty)
                AppShowMoreText(
                  text: reason,
                  maxLines: 1,
                  dialogTitle: 'Rejection reason',
                  dialogSubtitle: item.requestNumber,
                ),
            ],
          );
        },
      ),
      TableColumn<WithdrawalRequest>(
        title: 'Actions',
        width: AppSpacing.xxxl * 6,
        alignment: Alignment.center,
        cellBuilder: (item, index) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canUpdate && item.status.isPending) ...[
              AppButton.outline(
                size: .small,
                type: .success,
                tooltip: 'Accept withdrawal',
                icon: Icons.check_rounded,
                onPressed: () => _accept(item),
              ),
              AppSpacing.sm.w,
              AppButton.outline(
                size: .small,
                type: .danger,
                tooltip: 'Reject withdrawal',
                icon: Icons.close_rounded,
                onPressed: () => _reject(item),
              ),
              AppSpacing.sm.w,
            ],
            AppButton.outline(
              size: .small,
              type: .primary,
              tooltip: 'View User',
              icon: Icons.person_search_outlined,
              onPressed: () => UserDetailsScreen.showAsSidebar(
                context: context,
                userId: item.userId,
              ),
            ),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<WithdrawalListKey>(
      valueListenable: _listKeyNotifier,
      builder: (context, listKey, _) {
        final asyncState = ref.watch(withdrawalControllerProvider(listKey));
        final paginationState =
            asyncState.value ?? const PaginationState<WithdrawalRequest>();

        ref.listen(withdrawalControllerProvider(listKey), (previous, next) {
          next.showErrorSnackbar(
            fallbackErrorMessage: 'Failed to load withdrawals',
          );
        });

        return AdminPageBody(
          child: AdminTableBuilder<WithdrawalRequest>(
            title: 'Withdrawals',
            subtitle:
                'Review payout requests from guards and companies. Accepting '
                'deducts the amount from their wallet; rejecting needs a '
                'reason.',
            columns: _columns(paginationState),
            rowHeight: AppSpacing.xxxl * 2,
            tableData: paginationState.items,
            searchController: _searchController,
            showSearchField: true,
            currentPage: paginationState.page,
            totalEntries: paginationState.total,
            rowsPerPage: paginationState.pageSize,
            load: asyncState.isLoading,
            activeFilter: listKey.status,
            filterChips: WithdrawalFilterChips.list(),
            onFilterChanged: (status) =>
                _showList((status: status as WithdrawalStatus?)),
            onSearch: (query) {
              _controller.getPaginatedRecords(
                forceRefresh: true,
                search: query?.toString(),
              );
            },
            onRefresh: () =>
                _controller.getPaginatedRecords(forceRefresh: true),
            onPrevious: () =>
                _controller.getPaginatedRecords(page: paginationState.page - 1),
            onLoadMore: () =>
                _controller.getPaginatedRecords(page: paginationState.page + 1),
            onPageSelected: (page) =>
                _controller.getPaginatedRecords(page: page),
            onLimitChange: (limit) {
              _controller.getPaginatedRecords(
                forceRefresh: true,
                pageSize: limit,
              );
            },
          ),
        );
      },
    );
  }
}

/// The account to pay, with the account number copyable: the admin pays it by
/// hand, so it is shown in full.
class _BankDetails extends StatelessWidget {
  const _BankDetails({required this.request});

  final WithdrawalRequest request;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ifsc = request.ifscCode?.trim() ?? '';
    return InkWell(
      onTap: () {
        Clipboard.setData(ClipboardData(text: request.accountNumber));
        AppSnackbar.success('Account number copied');
      },
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${request.accountHolder} • ${request.bankName}',
            style: context.textTheme.bodyMedium?.decreaseSize(1).semiBold(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            ifsc.isEmpty
                ? request.accountNumber
                : '${request.accountNumber} • $ifsc',
            style: context.textTheme.bodySmall?.colour(
              colors.onSurfaceSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
