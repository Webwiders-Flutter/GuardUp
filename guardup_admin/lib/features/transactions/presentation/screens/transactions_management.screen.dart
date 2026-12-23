import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/bookings/presentation/screens/booking_details.screen.dart';
import '/features/promotions/presentation/screens/promotion_details.screen.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/shared/states/pagination.state.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/dashboard/models/dashboard_stats_models.dart';
import '/shared/widgets/dashboard/widgets/dashboard_dropdown_filter.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/misc/app_show_more_text.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '/shared/widgets/table/table_models.dart';
import '../../data/enums/transaction_reason.enum.dart';
import '../../data/enums/transaction_reference_type.enum.dart';
import '../../data/enums/transaction_status.enum.dart';
import '../../data/models/transaction.model.dart';
import '../../data/models/transaction_filters.model.dart';
import '../../di/transaction.providers.dart';
import '../controllers/transaction.controller.dart';
import '../models/transaction.filter_chips.dart';

/// Admin listing of all platform monetary transactions (`public.transactions`).
///
/// When [scopeFilter] is set (opened via "See Transactions" from a User,
/// Booking, or Ad detail), the table is scoped to that entity and displays a
/// dismissible active-filter chip.
class TransactionsManagementScreen extends ConsumerStatefulWidget {
  static const route = '/transactions';

  /// Query parameters holding the filter chips to preselect
  /// (`?status=completed&reason=booking_refund`).
  static const statusQueryParam = 'status';
  static const reasonQueryParam = 'reason';

  /// Location of the listing with the chips of [status] and [reason] selected.
  static String location({
    TransactionStatus? status,
    TransactionReason? reason,
  }) => status == null && reason == null
      ? route
      : Uri(
          path: route,
          queryParameters: {
            statusQueryParam: ?status?.apiValue,
            reasonQueryParam: ?reason?.apiValue,
          },
        ).toString();

  const TransactionsManagementScreen({
    super.key,
    this.scopeFilter,
    this.initialStatus,
    this.initialReason,
  });

  final TransactionScopeFilter? scopeFilter;
  final TransactionStatus? initialStatus;
  final TransactionReason? initialReason;

  @override
  ConsumerState<TransactionsManagementScreen> createState() =>
      _TransactionsManagementScreenState();
}

class _TransactionsManagementScreenState
    extends ConsumerState<TransactionsManagementScreen> {
  late final TextEditingController _searchController;
  late final ValueNotifier<TransactionListKey> _listKeyNotifier;

  TransactionController get _controller =>
      ref.read(transactionControllerProvider(_listKeyNotifier.value).notifier);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _listKeyNotifier = ValueNotifier<TransactionListKey>((
      status: widget.initialStatus,
      reason: widget.initialReason,
      scope: widget.scopeFilter,
    ));
  }

  @override
  void didUpdateWidget(covariant TransactionsManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scopeFilter != widget.scopeFilter ||
        oldWidget.initialStatus != widget.initialStatus ||
        oldWidget.initialReason != widget.initialReason) {
      // A new location decides the chips; a new scope alone keeps them.
      final chipsChanged =
          oldWidget.initialStatus != widget.initialStatus ||
          oldWidget.initialReason != widget.initialReason;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = _listKeyNotifier.value;
        _showList((
          status: chipsChanged ? widget.initialStatus : current.status,
          reason: chipsChanged ? widget.initialReason : current.reason,
          scope: widget.scopeFilter,
        ));
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _listKeyNotifier.dispose();
    super.dispose();
  }

  void _showList(TransactionListKey key) {
    _listKeyNotifier.value = key;
    ref
        .read(transactionControllerProvider(key).notifier)
        .getPaginatedRecords(
          forceRefresh: true,
          search: _searchController.text,
        );
  }

  void _openReference(TransactionModel item) {
    final refId = item.referenceId;
    final refType = item.referenceType;

    if ((refType == TransactionReferenceType.booking ||
            item.reason == TransactionReason.bookingPayment ||
            item.reason == TransactionReason.bookingRefund ||
            item.reason == TransactionReason.bookingPayout ||
            item.reason == TransactionReason.bookingCommission) &&
        refId != null &&
        refId.isNotEmpty) {
      BookingDetailsScreen.show(context: context, bookingId: refId);
      return;
    }

    if ((refType == TransactionReferenceType.promotion ||
            item.reason == TransactionReason.promotionPayment ||
            item.reason == TransactionReason.promotionRefund) &&
        refId != null &&
        refId.isNotEmpty) {
      PromotionDetailsScreen.show(context: context, promotionId: refId);
      return;
    }

    if ((refType == TransactionReferenceType.registration ||
            item.reason == TransactionReason.registrationPayment) &&
        refId != null &&
        refId.isNotEmpty) {
      UserDetailsScreen.showAsSidebar(context: context, userId: refId);
      return;
    }

    UserDetailsScreen.showAsSidebar(context: context, userId: item.userId);
  }

  void _copyValue(String label, String value) {
    Clipboard.setData(ClipboardData(text: value));
    AppSnackbar.show(message: '$label copied', type: SnackbarType.info);
  }

  List<TableColumn<TransactionModel>> _columns(
    PaginationState<TransactionModel> paginationState,
  ) {
    final colors = context.colors;
    final secondaryText = context.textTheme.bodySmall?.colour(
      colors.onSurfaceSecondary,
    );

    return [
      TableColumn<TransactionModel>(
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
      TableColumn<TransactionModel>(
        title: 'Transaction ID',
        width: AppSpacing.xxxl * 4.5,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Row(
          children: [
            Flexible(
              child: Text(
                item.id,
                style: secondaryText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            AppSpacing.xs.w,
            InkWell(
              onTap: () => _copyValue('Transaction ID', item.id),
              child: Icon(
                Icons.copy_rounded,
                size: AppSpacing.md,
                color: colors.onSurfaceSecondary,
              ),
            ),
          ],
        ),
      ),
      TableColumn<TransactionModel>(
        title: 'User',
        flex: 1,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) {
          final userName = item.user?.name.trim().isNotEmpty == true
              ? item.user!.name
              : item.userId;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Tooltip(
                message: 'View user details',
                child: InkWell(
                  onTap: () => UserDetailsScreen.showAsSidebar(
                    context: context,
                    userId: item.userId,
                  ),
                  child: Text(
                    userName,
                    style: context.textTheme.bodyMedium
                        ?.decreaseSize(1)
                        .semiBold()
                        .colour(colors.primary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (item.user?.email case final email?) ...[
                (AppSpacing.xs / 2).h,
                Text(
                  email,
                  style: secondaryText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          );
        },
      ),
      TableColumn<TransactionModel>(
        title: 'Description & Gateway',
        flex: 1,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              item.title,
              style: context.textTheme.bodyMedium?.medium(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (item.gateway != null || item.gatewayId != null) ...[
              (AppSpacing.xs / 2).h,
              Row(
                children: [
                  Flexible(
                    child: Text(
                      [
                        if (item.gateway != null) item.gateway!,
                        if (item.gatewayId != null) item.gatewayId!,
                      ].join(' · '),
                      style: secondaryText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (item.gatewayId != null) ...[
                    AppSpacing.xs.w,
                    InkWell(
                      onTap: () => _copyValue('Gateway ID', item.gatewayId!),
                      child: Icon(
                        Icons.copy_rounded,
                        size: AppSpacing.md,
                        color: colors.onSurfaceSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
      TableColumn<TransactionModel>(
        title: 'Reason',
        width: AppSpacing.xxxl * 4.5,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => QuickContainer(
          px: AppSpacing.sm,
          py: AppSpacing.xs / 2,
          radius: AppRadius.full,
          color: colors.primary.withValues(alpha: 0.1),
          border: Border.all(color: colors.primary.withValues(alpha: 0.25)),
          child: Text(
            item.reason.label,
            style: context.textTheme.labelSmall?.semiBold().colour(
              colors.primary,
            ),
          ),
        ),
      ),
      TableColumn<TransactionModel>(
        title: 'Amount',
        width: AppSpacing.xxxl * 3.5,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) {
          final sign = item.type.isCredit ? '+' : '-';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$sign\$${item.amount.toStringAsFixed(2)}',
                style: context.textTheme.bodyMedium?.semiBold().colour(
                  item.type.color(context),
                ),
              ),
              Text(item.type.label, style: secondaryText),
            ],
          );
        },
      ),
      TableColumn<TransactionModel>(
        title: 'Status',
        width: AppSpacing.xxxl * 4.5,
        alignment: Alignment.center,
        cellBuilder: (item, index) {
          final reason = item.rejectionReason?.trim() ?? '';
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              QuickContainer(
                px: AppSpacing.sm,
                py: AppSpacing.xs / 2,
                radius: AppRadius.full,
                color: item.status.color(context).withValues(alpha: 0.12),
                border: Border.all(
                  color: item.status.color(context).withValues(alpha: 0.35),
                ),
                child: Text(
                  item.status.label,
                  style: context.textTheme.labelSmall?.semiBold().colour(
                    item.status.color(context),
                  ),
                ),
              ),
              if (reason.isNotEmpty)
                AppShowMoreText(
                  text: reason,
                  maxLines: 1,
                  dialogTitle: 'Rejection reason',
                  dialogSubtitle: item.title,
                ),
            ],
          );
        },
      ),
      TableColumn<TransactionModel>(
        title: 'Created Date',
        width: AppSpacing.xxxl * 4.5,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Text(
          item.createdAt == null
              ? '—'
              : '${item.createdAt!.postDate} • ${item.createdAt!.time12h}',
          style: secondaryText,
        ),
      ),
      TableColumn<TransactionModel>(
        title: 'Reference',
        width: AppSpacing.xxxl * 3.5,
        alignment: Alignment.center,
        cellBuilder: (item, index) => AppButton.outline(
          size: .small,
          type: .primary,
          tooltip: 'Open referenced record',
          icon: Icons.open_in_new_rounded,
          onPressed: () => _openReference(item),
        ),
      ),
    ];
  }

  Widget _buildTotalEarningsBadge(BuildContext context, double? total) {
    return QuickContainer(
      px: AppSpacing.md,
      py: AppSpacing.sm,
      radius: AppRadius.sm,
      color: context.colors.success.withValues(alpha: 0.1),
      border: Border.all(color: context.colors.success.withValues(alpha: 0.35)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: AppSpacing.md,
            color: context.colors.success,
          ),
          AppSpacing.xs.w,
          Text(
            total == null
                ? 'Total Earnings: —'
                : 'Total Earnings: \$${total.toStringAsFixed(2)}',
            style: context.textTheme.labelMedium?.semiBold().colour(
              context.colors.success,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReasonDropdown(
    BuildContext context,
    TransactionListKey listKey,
  ) {
    return DashboardDropdownFilter<TransactionReason?>(
      prefixLabel: 'Type',
      selectedValue: listKey.reason,
      options: [
        const DashboardDropdownOption(label: 'All', value: null),
        for (final reason in TransactionReason.values)
          DashboardDropdownOption(label: reason.label, value: reason),
      ],
      onSelected: (nextReason) {
        _showList((
          status: listKey.status,
          reason: nextReason,
          scope: listKey.scope,
        ));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TransactionListKey>(
      valueListenable: _listKeyNotifier,
      builder: (context, listKey, _) {
        final asyncState = ref.watch(transactionControllerProvider(listKey));
        final totalEarnings = ref.watch(adminTotalEarningsProvider).value;
        final paginationState =
            asyncState.value ?? const PaginationState<TransactionModel>();
        final scope = listKey.scope;
        final reason = listKey.reason;

        return AdminPageBody(
          child: AdminTableBuilder<TransactionModel>(
            title: 'Transactions Management',
            subtitle:
                'Audit booking payments, refunds, provider earnings, '
                'platform commissions, and registration fees.',
            columns: _columns(paginationState),
            tableData: paginationState.items,
            searchController: _searchController,
            showSearchField: true,
            actions: [
              _buildTotalEarningsBadge(context, totalEarnings),
              _buildReasonDropdown(context, listKey),
            ],
            currentPage: paginationState.page,
            totalEntries: paginationState.total,
            rowsPerPage: paginationState.pageSize,
            onRowTap: _openReference,
            load: asyncState.isLoading,
            activeFilter: listKey.status,
            maxVisibleChips: 5,
            filterChips: TransactionStatusFilterChips.list(),
            activeFilters: [
              if (reason != null)
                (
                  label: 'Type: ${reason.label}',
                  icon: Icons.label_outline_rounded,
                  key: 'reason',
                  onRemove: () => _showList((
                    status: listKey.status,
                    reason: null,
                    scope: scope,
                  )),
                ),
              if (scope != null)
                (
                  label: scope.label,
                  icon: Icons.receipt_long_outlined,
                  key: 'scope',
                  onRemove: () => _showList((
                    status: listKey.status,
                    reason: reason,
                    scope: null,
                  )),
                ),
            ],
            onClearAllFilters: (scope != null || reason != null)
                ? () => _showList((
                    status: listKey.status,
                    reason: null,
                    scope: null,
                  ))
                : null,
            onFilterChanged: (status) => _showList((
              status: status as TransactionStatus?,
              reason: reason,
              scope: scope,
            )),
            onSearch: (query) {
              _controller.getPaginatedRecords(
                forceRefresh: true,
                search: query?.toString(),
              );
            },
            onRefresh: () async {
              ref.invalidate(adminTotalEarningsProvider);
              await _controller.getPaginatedRecords(forceRefresh: true);
            },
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
