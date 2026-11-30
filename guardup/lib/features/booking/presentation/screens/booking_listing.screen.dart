import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/features/auth/auth.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/navigation/app_tab_bar.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '../../bloc/bookings/bookings_bloc.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';
import '../../data/models/booking_filters.model.dart';
import '../widgets/booking_card.widget.dart';
import 'booking_detail.screen.dart';

/// Screen presenting dynamic paginated booking assignments with search and
/// status tabs (All, Confirmed, Completed, Pending).
class BookingListingScreen extends StatelessWidget {
  static const route = '/bookings';

  const BookingListingScreen({super.key});

  BookingFilters _initialFilters(BuildContext context) {
    final auth = context.read<AuthBloc>().state;
    final user = auth.user;
    if (user == null) return const BookingFilters();

    if (auth.isCompany && user.company != null) {
      return BookingFilters(companyId: user.company!.id);
    }
    if (auth.isGuard && user.bodyguard != null) {
      return BookingFilters(bodyguardId: user.bodyguard!.id);
    }
    return BookingFilters(customerId: user.id);
  }

  @override
  Widget build(BuildContext context) {
    final baseFilters = _initialFilters(context);
    return BlocProvider(
      create: (_) =>
          sl<BookingsBloc>(param1: baseFilters)
            ..add(const PaginationLoadRequested()),
      child: _BookingListingView(baseFilters: baseFilters),
    );
  }
}

class _BookingListingView extends StatefulWidget {
  const _BookingListingView({required this.baseFilters});

  final BookingFilters baseFilters;

  @override
  State<_BookingListingView> createState() => _BookingListingViewState();
}

class _BookingListingViewState extends State<_BookingListingView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchController = TextEditingController();
  late final PaginationController<BookingModel> _paginationController;
  Timer? _searchDebounce;

  static const List<String> _tabNames = [
    'All',
    'Confirmed',
    'Completed',
    'Pending',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabNames.length, vsync: this);
    _tabController.addListener(_onTabChanged);

    final bloc = context.read<BookingsBloc>();
    _paginationController = PaginationController<BookingModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async => bloc.add(const PaginationLoadRequested()),
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );

    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    final term = _searchController.text.trim();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(AppDurations.slow, () {
      if (!mounted) return;
      context.read<BookingsBloc>().add(PaginationSearchChanged(term));
    });
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) return;
    final base = widget.baseFilters;
    final filters = switch (_tabController.index) {
      1 => base.copyWith(
        statuses: const [BookingStatus.confirmed],
        isCompleted: false,
      ),
      2 => base.copyWith(
        statuses: const [BookingStatus.confirmed],
        isCompleted: true,
      ),
      3 => base.copyWith(
        statuses: const [BookingStatus.pending],
        isCompleted: null,
      ),
      _ => base.copyWith(statuses: null, isCompleted: null),
    };
    context.read<BookingsBloc>().add(BookingFiltersChanged(filters));
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _searchController.dispose();
    _paginationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = context.read<AuthBloc>().state.role;

    return BlocListener<BookingsBloc, BookingsState>(
      listenWhen: (previous, current) =>
          previous.pagination != current.pagination,
      listener: (context, state) =>
          _paginationController.updateState(state.pagination),
      child: Scaffold(
        appBar: AppAppBar.transparent(
          title: context.l10n.bookingTab,
          alignTitle: .left,
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: context.horizontalEdgeInsets,
                child: AppTextField.search(
                  controller: _searchController,
                  size: AppInputSize.small,
                  decoration: InputDecoration(
                    hintText: context.l10n.searchByNameClearanceOrSkill,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.xl.toBorderRadius,
                      borderSide: BorderSide(
                        color: context.colors.outlineVariant,
                      ),
                    ),
                    fillColor: context.colors.onPrimary,
                  ),
                  style: TextStyle(color: context.colors.onSurface),
                ),
              ),
              AppSpacing.md.h,
              AppTabBar.pill(controller: _tabController, tabNames: _tabNames),
              AppSpacing.md.h,
              Expanded(
                child: AppPagination<BookingModel>.list(
                  controller: _paginationController,
                  padding:
                      context.horizontalEdgeInsets + AppSpacing.md.yPadding,
                  separatorBuilder: (_, _) => AppSpacing.md.h,
                  itemBuilder: (context, booking, index) {
                    return BookingCard(
                      booking: booking,
                      role: role,
                      onTap: () => context.push(
                        BookingDetailScreen.routeFor(booking.id),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
