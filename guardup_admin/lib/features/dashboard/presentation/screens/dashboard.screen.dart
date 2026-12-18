import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_layout.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/dashboard/data/models/dashboard_booking_stats.model.dart';
import '/features/dashboard/data/models/dashboard_promotion_stats.model.dart';
import '/features/dashboard/data/models/dashboard_transaction_stats.model.dart';
import '/features/dashboard/data/models/dashboard_user_stats.model.dart';
import '/features/dashboard/di/dashboard.providers.dart';
import '/features/dashboard/presentation/controllers/dashboard_booking_stats.controller.dart';
import '/features/dashboard/presentation/controllers/dashboard_promotion_stats.controller.dart';
import '/features/dashboard/presentation/controllers/dashboard_stats.controller.dart';
import '/features/dashboard/presentation/controllers/dashboard_transaction_stats.controller.dart';
import '/features/transactions/data/enums/transaction_status.enum.dart';
import '/features/users/data/enums/user_status.enum.dart';
import '/shared/widgets/state/app_state_view.dart';
import '/shared/widgets/dashboard/models/dashboard_stats_models.dart';
import '/shared/widgets/dashboard/widgets/dashboard_dropdown_filter.dart';
import '/shared/widgets/dashboard/widgets/dashboard_stats_card.dart';

/// Executive Command Dashboard screen for GuardUp Admin.
/// Displays clean, modern KPI analytics cards for Users, Operatives, and Verification queues
/// following the architecture and design patterns of the Supplr admin portal.
class DashboardScreen extends ConsumerStatefulWidget {
  /// Route path of this screen.
  static const route = '/home';

  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final ValueNotifier<DashboardFilterParam> _roleFilterNotifier =
      ValueNotifier<DashboardFilterParam>((
        option: DateFilterOption.last30Days,
        customRange: null,
        role: null,
        status: null,
      ));

  final ValueNotifier<DashboardBookingFilterParam> _bookingFilterNotifier =
      ValueNotifier<DashboardBookingFilterParam>((
        option: DateFilterOption.last30Days,
        customRange: null,
      ));

  final ValueNotifier<DashboardPromotionFilterParam> _promotionFilterNotifier =
      ValueNotifier<DashboardPromotionFilterParam>((
        option: DateFilterOption.last30Days,
        customRange: null,
      ));

  final ValueNotifier<DashboardTransactionFilterParam>
  _transactionFilterNotifier = ValueNotifier<DashboardTransactionFilterParam>((
    option: DateFilterOption.last30Days,
    customRange: null,
    status: null,
  ));

  @override
  void dispose() {
    _promotionFilterNotifier.dispose();
    _transactionFilterNotifier.dispose();
    _roleFilterNotifier.dispose();
    _bookingFilterNotifier.dispose();
    super.dispose();
  }

  /// Whether the admin may see the stats of [resource]. A card for something
  /// the admin cannot read is not built at all, so it is not even fetched.
  bool _canSee(PermissionResource resource) =>
      ref.can(resource, PermissionAction.read);

  void _refreshAll() {
    if (_canSee(PermissionResource.users)) {
      ref
          .read(
            dashboardStatsControllerProvider(_roleFilterNotifier.value)
                .notifier,
          )
          .refresh();
    }
    if (_canSee(PermissionResource.bookings)) {
      ref
          .read(
            dashboardBookingStatsControllerProvider(
              _bookingFilterNotifier.value,
            ).notifier,
          )
          .refresh();
    }
    if (_canSee(PermissionResource.promotions)) {
      ref
          .read(
            dashboardPromotionStatsControllerProvider(
              _promotionFilterNotifier.value,
            ).notifier,
          )
          .refresh();
    }
    if (_canSee(PermissionResource.transactions)) {
      ref
          .read(
            dashboardTransactionStatsControllerProvider(
              _transactionFilterNotifier.value,
            ).notifier,
          )
          .refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.backgroundLight,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Top Header ──
            _buildTopHeader(context),
            AppSpacing.xl.h,

            // ── Users, Bookings, Ads and Transactions ──
            // Only the cards the admin may read. Two per row at most; stacked
            // on narrow content widths.
            LayoutBuilder(
              builder: (context, constraints) {
                final cards = <Widget>[
                  if (_canSee(PermissionResource.users))
                    _buildRoleCard(context),
                  if (_canSee(PermissionResource.bookings))
                    _buildBookingCard(context),
                  if (_canSee(PermissionResource.promotions))
                    _buildPromotionCard(context),
                  if (_canSee(PermissionResource.transactions))
                    _buildTransactionCard(context),
                ];

                if (cards.isEmpty) {
                  return const AppStateView.empty(
                    message: 'Nothing to show here',
                    subtitle:
                        'Your role does not include any dashboard statistics.',
                  );
                }

                final compact =
                    constraints.maxWidth < AppLayout.compactBreakpoint;
                final perRow = compact ? 1 : 2;
                return Column(
                  children: [
                    for (var i = 0; i < cards.length; i += perRow) ...[
                      if (i > 0) AppSpacing.xl.h,
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var j = i; j < i + perRow; j++) ...[
                            if (j > i) AppSpacing.xl.w,
                            Expanded(
                              child: j < cards.length
                                  ? cards[j]
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader(BuildContext context) {
    final colors = context.colors;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Dashboard Overview',
              style: context.textTheme.headlineSmall?.bold().colour(
                colors.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Real-time operational metrics across platform users, bodyguard operatives, and account compliance.',
              style: context.textTheme.bodyMedium?.colour(
                colors.onSurfaceSecondary,
              ),
            ),
          ],
        ),
        InkWell(
          onTap: _refreshAll,
          borderRadius: AppRadius.smRadius,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadius.smRadius,
              border: Border.all(color: colors.borderLight),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.refresh_rounded,
                  size: AppSpacing.md + 2,
                  color: colors.primary,
                ),
                AppSpacing.xs.w,
                Text(
                  'Refresh All',
                  style: context.textTheme.bodySmall?.semiBold().colour(
                    colors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Users by Platform Role Card (Filtered by Account Status)
  // ─────────────────────────────────────────────────────────────────────────────

  Widget _buildRoleCard(BuildContext context) {
    return ValueListenableBuilder<DashboardFilterParam>(
      valueListenable: _roleFilterNotifier,
      builder: (context, roleParam, _) {
        final userAsync = ref.watch(
          dashboardStatsControllerProvider(roleParam),
        );
        final stats = userAsync.value ?? DashboardUserStats.sample();
        final chartData = stats.toRoleChartData(
          context,
          statusFilter: roleParam.status,
        );

        return DashboardStatsCard(
          chartData: chartData,
          heading: 'Users',
          height: 350,
          initialChartType: ChartDisplayType.ring,
          initialDateFilter: roleParam.option,
          initialCustomRange: roleParam.customRange,
          isLoading: userAsync.isLoading,
          filters: [
            // Status dropdown filter (filters the role breakdown by account status)
            DashboardDropdownFilter<UserStatus?>(
              prefixLabel: 'Status',
              selectedValue: roleParam.status,
              options: [
                const DashboardDropdownOption(label: 'All', value: null),
                ...[
                  UserStatus.active,
                  UserStatus.approvalPending,
                  UserStatus.blocked,
                ].map(
                  (s) => DashboardDropdownOption(
                    label: s.label(context.l10n),
                    value: s,
                  ),
                ),
              ],
              onSelected: (selectedStatus) {
                _roleFilterNotifier.value = (
                  option: roleParam.option,
                  customRange: roleParam.customRange,
                  role: null,
                  status: selectedStatus,
                );
              },
            ),
          ],
          onDateFilterChanged: (option, customRange) {
            _roleFilterNotifier.value = (
              option: option,
              customRange: customRange,
              role: null,
              status: roleParam.status,
            );
          },
          onRefresh: () => ref
              .read(dashboardStatsControllerProvider(roleParam).notifier)
              .refresh(),
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Bookings by Status Card (each status opens the bookings list on its chip)
  // ─────────────────────────────────────────────────────────────────────────────

  Widget _buildBookingCard(BuildContext context) {
    return ValueListenableBuilder<DashboardBookingFilterParam>(
      valueListenable: _bookingFilterNotifier,
      builder: (context, param, _) {
        final bookingAsync = ref.watch(
          dashboardBookingStatsControllerProvider(param),
        );
        final stats = bookingAsync.value ?? const DashboardBookingStats.zero();

        return DashboardStatsCard(
          chartData: stats.toStatusChartData(context),
          heading: 'Bookings',
          height: 350,
          initialChartType: ChartDisplayType.bar,
          initialDateFilter: param.option,
          initialCustomRange: param.customRange,
          isLoading: bookingAsync.isLoading,
          onDateFilterChanged: (option, customRange) {
            _bookingFilterNotifier.value = (
              option: option,
              customRange: customRange,
            );
          },
          onRefresh: () => ref
              .read(dashboardBookingStatsControllerProvider(param).notifier)
              .refresh(),
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Ads by Status Card (each status opens the ads list on its chip)
  // ─────────────────────────────────────────────────────────────────────────────

  Widget _buildPromotionCard(BuildContext context) {
    return ValueListenableBuilder<DashboardPromotionFilterParam>(
      valueListenable: _promotionFilterNotifier,
      builder: (context, param, _) {
        final promotionAsync = ref.watch(
          dashboardPromotionStatsControllerProvider(param),
        );
        final stats =
            promotionAsync.value ?? const DashboardPromotionStats.zero();

        return DashboardStatsCard(
          chartData: stats.toStatusChartData(context),
          heading: 'Advertisements',
          height: 350,
          initialChartType: ChartDisplayType.card,
          initialDateFilter: param.option,
          initialCustomRange: param.customRange,
          isLoading: promotionAsync.isLoading,
          onDateFilterChanged: (option, customRange) {
            _promotionFilterNotifier.value = (
              option: option,
              customRange: customRange,
            );
          },
          onRefresh: () => ref
              .read(dashboardPromotionStatsControllerProvider(param).notifier)
              .refresh(),
        );
      },
    );
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Transactions by Reason Card (Status + Reason + Date Filters)
  // ─────────────────────────────────────────────────────────────────────────────

  Widget _buildTransactionCard(BuildContext context) {
    return ValueListenableBuilder<DashboardTransactionFilterParam>(
      valueListenable: _transactionFilterNotifier,
      builder: (context, param, _) {
        final txAsync = ref.watch(
          dashboardTransactionStatsControllerProvider(param),
        );
        final stats = txAsync.value ?? const DashboardTransactionStats.zero();

        return DashboardStatsCard(
          chartData: stats.toReasonChartData(
            context,
            statusFilter: param.status,
          ),
          heading: 'Transactions',
          height: 350,
          initialChartType: ChartDisplayType.ring,
          initialDateFilter: param.option,
          initialCustomRange: param.customRange,
          isLoading: txAsync.isLoading,
          filters: [
            DashboardDropdownFilter<TransactionStatus?>(
              prefixLabel: 'Status',
              selectedValue: param.status,
              options: [
                const DashboardDropdownOption(label: 'All', value: null),
                for (final status in TransactionStatus.values)
                  DashboardDropdownOption(label: status.label, value: status),
              ],
              onSelected: (selectedStatus) {
                _transactionFilterNotifier.value = (
                  option: param.option,
                  customRange: param.customRange,
                  status: selectedStatus,
                );
              },
            ),
          ],
          onDateFilterChanged: (option, customRange) {
            _transactionFilterNotifier.value = (
              option: option,
              customRange: customRange,
              status: param.status,
            );
          },
          onRefresh: () => ref
              .read(dashboardTransactionStatsControllerProvider(param).notifier)
              .refresh(),
        );
      },
    );
  }
}
