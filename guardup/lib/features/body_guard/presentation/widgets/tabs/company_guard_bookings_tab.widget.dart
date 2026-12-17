import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '/features/booking/booking.dart';
import '/shared/bloc/pagination/pagination.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';

/// Company View "Booking" Tab: Displays the operative's bookings feed powered by [AppPagination].
class CompanyGuardBookingsTabWidget extends StatelessWidget {
  final BodyGuardModel bodyguard;

  const CompanyGuardBookingsTabWidget({super.key, required this.bodyguard});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          sl<BookingsBloc>(param1: BookingFilters(bodyguardId: bodyguard.id))
            ..add(const PaginationLoadRequested()),
      child: const _CompanyGuardBookingsView(),
    );
  }
}

class _CompanyGuardBookingsView extends StatefulWidget {
  const _CompanyGuardBookingsView();

  @override
  State<_CompanyGuardBookingsView> createState() =>
      _CompanyGuardBookingsViewState();
}

class _CompanyGuardBookingsViewState extends State<_CompanyGuardBookingsView> {
  late final PaginationController<BookingModel> _controller;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<BookingsBloc>();
    _controller = PaginationController<BookingModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async => bloc.add(const PaginationLoadRequested()),
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<BookingsBloc, BookingsState>(
      listenWhen: (previous, current) =>
          previous.pagination != current.pagination,
      listener: (context, state) => _controller.updateState(state.pagination),
      child: AppPagination<BookingModel>.list(
        controller: _controller,
        padding: context.horizontalEdgeInsets + AppSpacing.lg.bPadding,
        separatorBuilder: (context, index) => AppSpacing.md.h,
        emptyBuilder: (context) => Center(
          child: Padding(
            padding: AppSpacing.xxl.allPadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: AppSizes.icon2Xl,
                  color: context.colors.outline,
                ),
                AppSpacing.md.h,
                Text(
                  context.l10n.noBookingsFound,
                  style: context.textTheme.titleSmall?.semiBold(),
                ),
                AppSpacing.xs.h,
                Text(
                  context.l10n.thereAreNoActiveOrPast,
                  style: context.textTheme.bodySmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        itemBuilder: (context, booking, index) {
          return BookingCard(
            booking: booking,
            role: UserRole.company,
            noAction: true,
          );
        },
      ),
    );
  }
}
