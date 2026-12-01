import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/booking.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/shared/states/pagination.state.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '/shared/widgets/table/table_models.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_filters.model.dart';
import '../../di/booking.providers.dart';
import '../controllers/booking.controller.dart';
import '../widgets/booking_details.panel.dart';
import '../widgets/booking_status_chip.widget.dart';

/// Admin listing of bookings, one tab per status. Read-only apart from
/// deleting a booking: the parties manage bookings in the app.
///
/// When [partyFilter] is set (opened with "See Bookings" from a user's
/// details) the table is scoped to that customer, company or bodyguard and
/// shows a dismissible active-filter chip.
class BookingsManagementScreen extends ConsumerStatefulWidget {
  static const route = '/bookings';

  /// Status tabs, in display order (null = all).
  static const statuses = <BookingStatus?>[
    null,
    BookingStatus.pending,
    BookingStatus.confirmed,
    BookingStatus.rejected,
    BookingStatus.cancelled,
  ];

  const BookingsManagementScreen({super.key, this.partyFilter});

  final BookingPartyFilter? partyFilter;

  @override
  ConsumerState<BookingsManagementScreen> createState() =>
      _BookingsManagementScreenState();
}

class _BookingsManagementScreenState
    extends ConsumerState<BookingsManagementScreen> {
  late final TextEditingController _searchController;
  late final ValueNotifier<BookingListKey> _listKeyNotifier;

  BookingController get _controller =>
      ref.read(bookingControllerProvider(_listKeyNotifier.value).notifier);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _listKeyNotifier = ValueNotifier<BookingListKey>((
      status: null,
      party: widget.partyFilter,
    ));
  }

  /// The shell keeps this screen alive: a new "See Bookings" navigation only
  /// changes [BookingsManagementScreen.partyFilter].
  @override
  void didUpdateWidget(covariant BookingsManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.partyFilter != widget.partyFilter) {
      _showList((status: null, party: widget.partyFilter));
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _listKeyNotifier.dispose();
    super.dispose();
  }

  /// Switches to the listing [key], reloading it with the current search.
  void _showList(BookingListKey key) {
    _listKeyNotifier.value = key;
    ref
        .read(bookingControllerProvider(key).notifier)
        .getPaginatedRecords(
          forceRefresh: true,
          search: _searchController.text,
        );
  }

  void _openDetails(BookingModel booking) {
    BookingDetailsPanel.show(context: context, bookingId: booking.id);
  }

  Future<void> _confirmDelete(BookingModel item) async {
    final confirmation = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: 'Booking ${item.bookingNumber}',
    );
    if (confirmation?.action != PopupAction.confirm || !mounted) return;

    final result = await _controller.deleteBooking(item.id);
    if (!mounted) return;
    result.handleResult(
      successMessage: 'Booking ${item.bookingNumber} deleted successfully',
      fallbackErrorMessage: 'Failed to delete booking',
    );
  }

  void _copyBookingNumber(BookingModel item) {
    Clipboard.setData(ClipboardData(text: item.bookingNumber));
    AppSnackbar.show(message: 'Booking number copied', type: SnackbarType.info);
  }

  List<TableColumn<BookingModel>> _columns(
    PaginationState<BookingModel> paginationState,
  ) {
    final colors = context.colors;
    final secondaryText = context.textTheme.bodySmall?.colour(
      colors.onSurfaceSecondary,
    );

    return [
      TableColumn<BookingModel>(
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
      TableColumn<BookingModel>(
        title: 'Booking Number',
        width: AppSpacing.xxxl * 5,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Row(
          children: [
            QuickContainer(
              px: AppSpacing.sm,
              py: AppSpacing.xs / 2,
              radius: AppRadius.xs,
              color: colors.primary.withValues(alpha: 0.08),
              border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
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
              onPressed: () => _copyBookingNumber(item),
            ),
          ],
        ),
      ),
      TableColumn<BookingModel>(
        title: 'Customer',
        flex: 1,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Column(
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
            if (item.customer?.email case final email?) ...[
              (AppSpacing.xs / 2).h,
              Text(
                email,
                style: secondaryText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
      TableColumn<BookingModel>(
        title: 'Assignment',
        width: AppSpacing.xxxl * 4,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Column(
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
                  item.guardsLabel,
                  style: context.textTheme.bodyMedium?.medium(),
                ),
              ],
            ),
            (AppSpacing.xs / 2).h,
            Text(
              item.companyDisplayName,
              style: secondaryText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      TableColumn<BookingModel>(
        title: 'Duration & Slots',
        width: AppSpacing.xxxl * 5,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) {
          final slots = item.bookingSlots.length;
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
                '$slots schedule slot${slots == 1 ? '' : 's'}',
                style: secondaryText,
              ),
            ],
          );
        },
      ),
      TableColumn<BookingModel>(
        title: 'Total Amount',
        width: AppSpacing.xxxl * 3,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Text(
          item.totalAmount.toUsdAmount,
          style: context.textTheme.bodyMedium?.bold().colour(colors.primary),
        ),
      ),
      TableColumn<BookingModel>(
        title: 'Status',
        width: AppSpacing.xxxl * 4,
        alignment: Alignment.center,
        cellBuilder: (item, index) => BookingStatusChip(booking: item),
      ),
      TableColumn<BookingModel>(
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
      TableColumn<BookingModel>(
        title: 'Actions',
        width: AppSpacing.xxxl * 4,
        alignment: Alignment.center,
        cellBuilder: (item, index) => Row(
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
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<BookingListKey>(
      valueListenable: _listKeyNotifier,
      builder: (context, listKey, _) {
        final asyncState = ref.watch(bookingControllerProvider(listKey));
        final paginationState =
            asyncState.value ?? const PaginationState<BookingModel>();
        final party = listKey.party;

        return AdminPageBody(
          child: AdminTableBuilder<BookingModel>(
            title: 'Booking Management',
            subtitle:
                'Monitor bodyguard assignments, schedules, financial '
                'breakdowns and booking status.',
            columns: _columns(paginationState),
            tableData: paginationState.items,
            searchController: _searchController,
            showSearchField: true,
            currentPage: paginationState.page,
            totalEntries: paginationState.total,
            rowsPerPage: paginationState.pageSize,
            onRowTap: _openDetails,
            load: asyncState.isLoading,
            activeFilter: listKey.status,
            filterChips: [
              for (final status in BookingsManagementScreen.statuses)
                (label: status?.label() ?? 'All', value: status),
            ],
            // Party filter chip: shown when opened from a user's details.
            activeFilters: [
              if (party != null)
                (
                  label: '${party.party.label()}: ${party.name}',
                  icon: party.party.icon,
                  key: 'party',
                  onRemove: () =>
                      _showList((status: listKey.status, party: null)),
                ),
            ],
            onClearAllFilters: party != null
                ? () => _showList((status: listKey.status, party: null))
                : null,
            onFilterChanged: (status) =>
                _showList((status: status as BookingStatus?, party: party)),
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
