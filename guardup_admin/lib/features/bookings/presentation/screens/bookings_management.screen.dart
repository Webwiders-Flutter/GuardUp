import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/shared/states/pagination.state.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '/shared/widgets/table/table_models.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../../di/booking.providers.dart';
import '../controllers/booking.controller.dart';
import '../widgets/booking_details.panel.dart';

/// Enterprise Admin screen for monitoring, filtering, and auditing client security bookings.
class BookingsManagementScreen extends ConsumerStatefulWidget {
  static const route = '/bookings';

  final BookingStatus? initialStatus;

  const BookingsManagementScreen({super.key, this.initialStatus});

  @override
  ConsumerState<BookingsManagementScreen> createState() =>
      _BookingsManagementScreenState();
}

class _BookingsManagementScreenState
    extends ConsumerState<BookingsManagementScreen> {
  late final TextEditingController _searchController;
  late final ValueNotifier<BookingStatus?> _activeStatusNotifier;

  BookingController get _controller =>
      ref.read(bookingControllerProvider(_activeStatusNotifier.value).notifier);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _activeStatusNotifier = ValueNotifier<BookingStatus?>(widget.initialStatus);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _activeStatusNotifier.dispose();
    super.dispose();
  }

  void _openDetails(BookingModel booking) {
    BookingDetailsPanel.show(context: context, bookingId: booking.id);
  }

  Future<void> _confirmDelete(BookingModel item) async {
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: 'Booking ${item.bookingNumber}',
    );

    if (result?.action == PopupAction.confirm && mounted) {
      await _controller.deleteBooking(item.id);
      ref
          .read(bookingControllerProvider(null).notifier)
          .removeBookingById(item.id);
      ref
          .read(bookingControllerProvider(item.status).notifier)
          .removeBookingById(item.id);

      if (mounted) {
        AppSnackbar.show(
          message: 'Booking ${item.bookingNumber} deleted successfully',
          type: SnackbarType.success,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return ValueListenableBuilder<BookingStatus?>(
      valueListenable: _activeStatusNotifier,
      builder: (context, activeStatus, _) {
        final asyncState = ref.watch(bookingControllerProvider(activeStatus));
        final paginationState =
            asyncState.value ??
            PaginationState<BookingModel>(
              items: [],
              page: 1,
              pageSize: 20,
              total: 0,
            );

        final columns = <TableColumn<BookingModel>>[
          TableColumn<BookingModel>(
            title: '#',
            width: AppSpacing.xxxl + AppSpacing.lg,
            alignment: Alignment.center,
            cellBuilder: (item, index) {
              return Text(
                (paginationState.pageSize * (paginationState.page - 1) +
                        index +
                        1)
                    .toString(),
                style: context.textTheme.bodyMedium
                    ?.decreaseSize(1)
                    .medium()
                    .colour(colors.onSurfaceSecondary),
                textAlign: TextAlign.center,
              );
            },
          ),
          TableColumn<BookingModel>(
            title: 'Booking Number',
            width: AppSpacing.xxxl * 5,
            alignment: Alignment.centerLeft,
            cellBuilder: (item, index) {
              return Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs / 2,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: colors.primary.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Text(
                      item.bookingNumber,
                      style: context.textTheme.bodySmall?.semiBold().colour(
                        colors.primary,
                      ),
                    ),
                  ),
                  AppSpacing.xs.w,
                  IconButton(
                    icon: Icon(
                      Icons.copy_rounded,
                      size: AppSpacing.md,
                      color: colors.onSurfaceSecondary,
                    ),
                    tooltip: 'Copy Booking #',
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: item.bookingNumber),
                      );
                      AppSnackbar.show(
                        message: 'Booking number copied',
                        type: SnackbarType.info,
                      );
                    },
                  ),
                ],
              );
            },
          ),
          TableColumn<BookingModel>(
            title: 'Customer',
            flex: 1,
            alignment: Alignment.centerLeft,
            cellBuilder: (item, index) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Tooltip(
                    message: 'View customer details',
                    child: InkWell(
                      onTap: () => UserDetailsScreen.showAsSidebar(
                        context: context,
                        userId: item.customerId,
                      ),
                      child: Text(
                        item.customerDisplayName,
                        style: context.textTheme.bodyMedium
                            ?.decreaseSize(1)
                            .semiBold()
                            .colour(colors.primary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (item.customer?.email != null) ...[
                    (AppSpacing.xs / 2).h,
                    Text(
                      item.customer!.email,
                      style: context.textTheme.bodySmall?.colour(
                        colors.onSurfaceSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              );
            },
          ),
          TableColumn<BookingModel>(
            title: 'Assignment',
            width: AppSpacing.xxxl * 4,
            alignment: Alignment.centerLeft,
            cellBuilder: (item, index) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: AppSpacing.md,
                        color: colors.primary,
                      ),
                      AppSpacing.xs.w,
                      Text(
                        '${item.guardCount} Guard${item.guardCount > 1 ? 's' : ''}',
                        style: context.textTheme.bodyMedium?.medium(),
                      ),
                    ],
                  ),
                  (AppSpacing.xs / 2).h,
                  Text(
                    item.isCompanyBooking
                        ? item.companyDisplayName
                        : 'Independent',
                    style: context.textTheme.bodySmall?.colour(
                      colors.onSurfaceSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              );
            },
          ),
          TableColumn<BookingModel>(
            title: 'Duration & Slots',
            width: AppSpacing.xxxl * 5,
            alignment: Alignment.centerLeft,
            cellBuilder: (item, index) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${item.calculatedDuration.toStringAsFixed(1)} hrs total',
                    style: context.textTheme.bodyMedium?.semiBold(),
                  ),
                  (AppSpacing.xs / 2).h,
                  Text(
                    '${item.bookingSlots.length} schedule slot${item.bookingSlots.length != 1 ? 's' : ''}',
                    style: context.textTheme.bodySmall?.colour(
                      colors.onSurfaceSecondary,
                    ),
                  ),
                ],
              );
            },
          ),
          TableColumn<BookingModel>(
            title: 'Total Amount',
            width: AppSpacing.xxxl * 3,
            alignment: Alignment.centerLeft,
            cellBuilder: (item, index) {
              return Text(
                item.totalAmount.toUsdAmount,
                style: context.textTheme.bodyMedium?.bold().colour(
                  colors.primary,
                ),
              );
            },
          ),
          TableColumn<BookingModel>(
            title: 'Status',
            width: AppSpacing.xxxl * 4,
            alignment: Alignment.center,
            cellBuilder: (item, index) {
              return AppChip(
                color: item.status.badgeColor(context),
                title: item.status.label,
                icon: item.status.icon,
                size: AppChipSize.small,
              );
            },
          ),
          TableColumn<BookingModel>(
            title: 'Created Date',
            width: AppSpacing.xxxl * 4.5,
            alignment: Alignment.centerLeft,
            cellBuilder: (item, index) {
              return Text(
                item.createdAt != null
                    ? '${item.createdAt!.postDate} • ${item.createdAt!.time12h}'
                    : '—',
                style: context.textTheme.bodySmall?.colour(
                  colors.onSurfaceSecondary,
                ),
              );
            },
          ),
          TableColumn<BookingModel>(
            title: 'Actions',
            width: AppSpacing.xxxl * 4,
            alignment: Alignment.center,
            cellBuilder: (item, index) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppButton.outline(
                    size: .small,
                    type: .danger,
                    tooltip: 'Delete Booking',
                    icon: Icons.delete_outline_rounded,
                    onPressed: () => _confirmDelete(item),
                  ),
                  AppSpacing.xs.w,
                  AppButton.outline(
                    size: .small,
                    type: .primary,
                    tooltip: 'View Details',
                    icon: Icons.visibility_outlined,
                    onPressed: () => _openDetails(item),
                  ),
                ],
              );
            },
          ),
        ];

        return AdminPageBody(
          child: AdminTableBuilder<BookingModel>(
            title: 'Booking Management',
            subtitle: 'Monitor live bodyguard assignments, schedules, financial breakdowns, and dispatch status.',
            columns: columns,
            tableData: paginationState.items,
            searchController: _searchController,
            showSearchField: true,
            currentPage: paginationState.page,
            totalEntries: paginationState.total,
            rowsPerPage: paginationState.pageSize,
            onRowTap: _openDetails,
            load: asyncState.isLoading,
            activeFilter: activeStatus,
            filterChips: const [
              (label: 'All', value: null),
              (label: 'Pending', value: BookingStatus.pending),
              (label: 'Confirmed', value: BookingStatus.confirmed),
              (label: 'Ongoing', value: BookingStatus.onGoing),
              (label: 'Completed', value: BookingStatus.completed),
              (label: 'Cancelled', value: BookingStatus.cancelled),
            ],
            onFilterChanged: (status) {
              _activeStatusNotifier.value = status;
              ref
                  .read(bookingControllerProvider(status).notifier)
                  .getPaginatedRecords(forceRefresh: true);
            },
            onSearch: (query) {
              _controller.getPaginatedRecords(
                forceRefresh: true,
                search: query?.toString(),
              );
            },
            onRefresh: () async {
              await _controller.getPaginatedRecords(forceRefresh: true);
            },
            onPrevious: () async {
              await _controller.getPaginatedRecords(
                page: paginationState.page - 1,
              );
            },
            onLoadMore: () async {
              await _controller.getPaginatedRecords(
                page: paginationState.page + 1,
              );
            },
            onPageSelected: (page) async {
              await _controller.getPaginatedRecords(page: page);
            },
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
