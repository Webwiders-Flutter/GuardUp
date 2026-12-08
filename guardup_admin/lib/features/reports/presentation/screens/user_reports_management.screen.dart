import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/core/extensions/user_report.extension.dart';
import '/features/bookings/presentation/screens/booking_details.screen.dart';
import '/features/users/data/models/user_model.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/shared/states/pagination.state.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '/shared/widgets/table/table_models.dart';
import '../../data/enums/user_report_status.enum.dart';
import '../../data/models/user_report.model.dart';
import '../../data/models/user_report_filters.model.dart';
import '../../di/user_report.providers.dart';
import '../controllers/user_report.controller.dart';
import '../models/user_report.filter_chips.dart';
import '../widgets/user_report_status_chip.widget.dart';
import 'user_report_details.screen.dart';

/// Admin listing of user reports, one chip per status.
///
/// When [bookingFilter] is set (opened with "See Reports" from a booking's
/// details) the table shows that booking only, with a dismissible chip.
class UserReportsManagementScreen extends ConsumerStatefulWidget {
  static const route = '/reports';

  /// Query parameter holding the status chip to preselect (`?status=PENDING`).
  static const statusQueryParam = 'status';

  /// Location of the listing with [status]'s filter chip selected.
  static String location(UserReportStatus? status) => status == null
      ? route
      : Uri(
          path: route,
          queryParameters: {statusQueryParam: status.apiValue},
        ).toString();

  const UserReportsManagementScreen({
    super.key,
    this.bookingFilter,
    this.initialStatus,
  });

  final ReportBookingFilter? bookingFilter;

  /// Status chip selected when the screen is opened (null = All).
  final UserReportStatus? initialStatus;

  @override
  ConsumerState<UserReportsManagementScreen> createState() =>
      _UserReportsManagementScreenState();
}

class _UserReportsManagementScreenState
    extends ConsumerState<UserReportsManagementScreen> {
  late final TextEditingController _searchController;
  late final ValueNotifier<UserReportListKey> _listKeyNotifier;

  UserReportController get _controller =>
      ref.read(userReportControllerProvider(_listKeyNotifier.value).notifier);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _listKeyNotifier = ValueNotifier<UserReportListKey>((
      status: widget.initialStatus,
      booking: widget.bookingFilter,
    ));
  }

  /// The shell keeps this screen alive: a new navigation only changes the
  /// widget's filters.
  @override
  void didUpdateWidget(covariant UserReportsManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bookingFilter != widget.bookingFilter ||
        oldWidget.initialStatus != widget.initialStatus) {
      _showList((status: widget.initialStatus, booking: widget.bookingFilter));
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _listKeyNotifier.dispose();
    super.dispose();
  }

  /// Switches to the listing [key], reloading it with the current search.
  void _showList(UserReportListKey key) {
    _listKeyNotifier.value = key;
    ref
        .read(userReportControllerProvider(key).notifier)
        .getPaginatedRecords(
          forceRefresh: true,
          search: _searchController.text,
        );
  }

  void _openDetails(UserReportModel report) {
    UserReportDetailsScreen.show(context: context, reportId: report.id);
  }

  Widget _partyCell(UserModel? user) {
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        InkWell(
          onTap: user == null
              ? null
              : () => UserDetailsScreen.showAsSidebar(
                  context: context,
                  userId: user.id,
                ),
          child: Text(
            user.reportName,
            style: context.textTheme.bodyMedium
                ?.decreaseSize(1)
                .semiBold()
                .colour(colors.primary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (user != null) ...[
          (AppSpacing.xs / 2).h,
          Text(
            user.role.label(),
            style: context.textTheme.bodySmall?.colour(
              colors.onSurfaceSecondary,
            ),
          ),
        ],
      ],
    );
  }

  List<TableColumn<UserReportModel>> _columns(
    PaginationState<UserReportModel> paginationState,
  ) {
    final colors = context.colors;
    final secondaryText = context.textTheme.bodySmall?.colour(
      colors.onSurfaceSecondary,
    );

    return [
      TableColumn<UserReportModel>(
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
      TableColumn<UserReportModel>(
        title: 'Reported Account',
        flex: 1,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => _partyCell(item.reported),
      ),
      TableColumn<UserReportModel>(
        title: 'Reported By',
        flex: 1,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => _partyCell(item.reporter),
      ),
      TableColumn<UserReportModel>(
        title: 'Reason',
        width: AppSpacing.xxxl * 5,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Text(
          item.reason.label(),
          style: context.textTheme.bodyMedium?.medium(),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      TableColumn<UserReportModel>(
        title: 'Booking',
        width: AppSpacing.xxxl * 4,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) {
          final booking = item.booking;
          if (booking == null) return Text('—', style: secondaryText);
          return InkWell(
            onTap: () => BookingDetailsScreen.show(
              context: context,
              bookingId: booking.id,
            ),
            child: Text(
              booking.bookingNumber,
              style: context.textTheme.bodySmall?.semiBold().colour(
                colors.primary,
              ),
            ),
          );
        },
      ),
      TableColumn<UserReportModel>(
        title: 'Status',
        width: AppSpacing.xxxl * 4,
        alignment: Alignment.center,
        cellBuilder: (item, index) => UserReportStatusChip(status: item.status),
      ),
      TableColumn<UserReportModel>(
        title: 'Reported On',
        width: AppSpacing.xxxl * 4.5,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) {
          final createdAt = item.createdAt?.toLocal();
          return Text(
            createdAt == null
                ? '—'
                : '${createdAt.postDate} • ${createdAt.time12h}',
            style: secondaryText,
          );
        },
      ),
      TableColumn<UserReportModel>(
        title: 'Actions',
        width: AppSpacing.xxxl * 3,
        alignment: Alignment.center,
        cellBuilder: (item, index) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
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
    return ValueListenableBuilder<UserReportListKey>(
      valueListenable: _listKeyNotifier,
      builder: (context, listKey, _) {
        final asyncState = ref.watch(userReportControllerProvider(listKey));
        final paginationState =
            asyncState.value ?? const PaginationState<UserReportModel>();
        final booking = listKey.booking;
        void clearBooking() =>
            _showList((status: listKey.status, booking: null));

        return AdminPageBody(
          child: AdminTableBuilder<UserReportModel>(
            title: 'Report Management',
            subtitle:
                'Review reports filed against customers, bodyguards and '
                'companies.',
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
            maxVisibleChips: 5,
            filterChips: UserReportFilterChips.list(),
            activeFilters: [
              if (booking != null)
                (
                  label: 'Booking: ${booking.bookingNumber}',
                  icon: Icons.calendar_month_outlined,
                  key: 'booking',
                  onRemove: clearBooking,
                ),
            ],
            onClearAllFilters: booking != null ? clearBooking : null,
            onFilterChanged: (status) => _showList((
              status: status as UserReportStatus?,
              booking: booking,
            )),
            onSearch: (query) => _controller.getPaginatedRecords(
              forceRefresh: true,
              search: query?.toString(),
            ),
            onRefresh: () =>
                _controller.getPaginatedRecords(forceRefresh: true),
            onPrevious: () =>
                _controller.getPaginatedRecords(page: paginationState.page - 1),
            onLoadMore: () =>
                _controller.getPaginatedRecords(page: paginationState.page + 1),
            onPageSelected: (page) =>
                _controller.getPaginatedRecords(page: page),
            onLimitChange: (limit) => _controller.getPaginatedRecords(
              forceRefresh: true,
              pageSize: limit,
            ),
          ),
        );
      },
    );
  }
}
