import '/features/body_guard/presentation/widgets/availability_not_set_banner.widget.dart';
import '/core/extensions/availability.extension.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '/core/constants/app_constants.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/extensions/user_document.extension.dart';
import '/core/state/api_state.dart';
import '/features/auth/auth.dart';
import '/features/booking/booking.dart';
import '/features/booking/presentation/widgets/booking_action_helper.dart';
import '/features/booking/presentation/widgets/booking_list_skeleton.dart';
import '/features/body_guard/presentation/screens/body_guard_profile.screen.dart';
import '/features/documents/documents.dart';
import '/features/payments/payments.dart';
import '/features/settings/settings.dart';
import '/gen/assets.gen.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/models/record_owner.model.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/pagination/pagination.state.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/sections/document_expiry_banner.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '/core/extensions/localization.extension.dart';
import '/features/booking/presentation/widgets/location_sharing_resume_scope.widget.dart';

/// Operative dashboard / home screen presenting:
/// - Header profile in [AppAppBar] with notifications
/// - Metric overview cards (Earnings, Bookings, Rating) using [WrapperCard]
/// - Latest bookings feed powered by [AppPagination] and [BookingCard] (guard perspective)
/// - Transaction history feed powered by [AppPagination] and [TransactionCard.card]
class BodyGuardHomeScreen extends StatelessWidget {
  /// Shared `/home` route: one shell tab whose builder in `app_router.dart`
  /// shows the customer, company or bodyguard home based on the session role.
  static const route = '/home';

  const BodyGuardHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthBloc>().state.user;
    final userId = user?.id ?? '';
    final bodyguardId = user?.bodyguard?.id;

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<DocumentsBloc>(
            param1: AccountOwner(userId),
            param2: UserRole.guard,
          )..add(const DocumentsStarted()),
        ),
        BlocProvider(
          create: (_) => sl<BookingsBloc>(
            param1: BookingFilters(bodyguardId: bodyguardId),
            param2: AppConstants.homePreviewLimit,
          )..add(const PaginationLoadRequested()),
        ),
        BlocProvider(create: (_) => sl<BookingActionCubit>()),
        BlocProvider(
          create: (_) =>
              sl<TransactionsBloc>()..add(const PaginationLoadRequested()),
        ),
        // The "Bookings" stat: accepted and finished bookings of this guard.
        BlocProvider(
          create: (_) {
            final bloc = sl<BookingCountBloc>(
              param1: BookingFilters(
                bodyguardId: bodyguardId,
                statuses: const [
                  BookingStatus.confirmed,
                  BookingStatus.completed,
                ],
              ),
            );
            if (bodyguardId != null) bloc.add(const BookingCountRequested());
            return bloc;
          },
        ),
        // The "Earnings" stat: the wallet balance.
        BlocProvider(create: (_) => sl<WalletBalanceCubit>()..load()),
      ],
      child: const LocationSharingResumeScope(child: _BodyGuardHomeView()),
    );
  }
}

class _BodyGuardHomeView extends StatefulWidget {
  const _BodyGuardHomeView();

  @override
  State<_BodyGuardHomeView> createState() => _BodyGuardHomeViewState();
}

class _BodyGuardHomeViewState extends State<_BodyGuardHomeView> {
  late final PaginationController<BookingModel> _bookingsPaginationController;
  late final PaginationController<TransactionModel>
  _transactionsPaginationController;

  @override
  void initState() {
    super.initState();

    final bookingsBloc = context.read<BookingsBloc>();
    _bookingsPaginationController = PaginationController<BookingModel>(
      initialState: _bookingPreview(bookingsBloc.state.pagination),
      onRefresh: () async => bookingsBloc.add(const PaginationLoadRequested()),
    );

    final transactionsBloc = context.read<TransactionsBloc>();
    _transactionsPaginationController = PaginationController<TransactionModel>(
      initialState: _transactionPreview(transactionsBloc.state.pagination),
      onRefresh: () async =>
          transactionsBloc.add(const PaginationLoadRequested()),
    );
  }

  PaginationState<BookingModel> _bookingPreview(
    PaginationState<BookingModel> state,
  ) {
    return state.copyWith(
      items: state.items.take(AppConstants.homePreviewLimit).toList(),
      explicitIsLastPage: true,
    );
  }

  PaginationState<TransactionModel> _transactionPreview(
    PaginationState<TransactionModel> state,
  ) {
    return state.copyWith(
      items: state.items.take(AppConstants.homePreviewLimit).toList(),
      explicitIsLastPage: true,
    );
  }

  @override
  void dispose() {
    _bookingsPaginationController.dispose();
    _transactionsPaginationController.dispose();
    super.dispose();
  }

  // ── Guard Clickflow Handlers ───────────────────────────────────────────────

  Future<void> _openBookingDetails(BookingModel booking) async {
    final didMutate = await context.push<bool>(
      BookingDetailScreen.routeFor(booking.id),
    );
    if (didMutate == true && mounted) {
      context.read<BookingsBloc>().add(const PaginationLoadRequested());
      _reloadStats(context);
    }
  }

  /// The numbers in the stat cards change when a booking is accepted,
  /// finished or paid out.
  void _reloadStats(BuildContext context) {
    context.read<BookingCountBloc>().add(const BookingCountRequested());
    context.read<WalletBalanceCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<BookingsBloc, BookingsState>(
          listenWhen: (previous, current) =>
              previous.pagination != current.pagination,
          listener: (context, state) => _bookingsPaginationController
              .updateState(_bookingPreview(state.pagination)),
        ),
        BlocListener<BookingActionCubit, ApiState<BookingModel>>(
          listener: (context, actionState) {
            if (actionState.isSuccess) {
              final updated = actionState.dataOrNull;
              if (updated != null) {
                BookingActionHelper.showStatusSuccessSnackbar(
                  context,
                  updated.status,
                );
              }
              context.read<BookingsBloc>().add(const PaginationLoadRequested());
              _reloadStats(context);
            } else if (actionState.isFailure) {
              AppSnackbar.error(
                context.apiErrorText(
                  actionState.errorOrNull,
                  fallback: actionState.errorMessageOrNull,
                ),
              );
            }
          },
        ),
        BlocListener<TransactionsBloc, TransactionsState>(
          listenWhen: (prev, curr) => prev.pagination != curr.pagination,
          listener: (context, state) {
            _transactionsPaginationController.updateState(
              _transactionPreview(state.pagination),
            );
          },
        ),
      ],
      child: Scaffold(
        appBar: AppAppBar.transparent(
          automaticallyImplyLeading: false,
          alignTitle: .left,
          titleWidget: _buildAppBarTitle(context),
          showNotificationIcon: true,
          showBackIcon: false,
          bottom: PreferredSize(
            preferredSize: Size(double.infinity, 2),
            child: QuickContainer(color: context.colors.outlineVariant, h: 0.5),
          ),
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              context.read<BookingsBloc>().add(const PaginationLoadRequested());
              context.read<TransactionsBloc>().add(
                const PaginationLoadRequested(),
              );
              _reloadStats(context);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSpacing.lg.h,

                  BlocListener<AuthBloc, AuthState>(
                    listenWhen: (prev, curr) =>
                        prev.user?.documents != curr.user?.documents,
                    listener: (context, auth) {
                      final docs = auth.user?.documents;
                      if (docs != null) {
                        context.read<DocumentsBloc>().add(
                          DocumentsSynced(docs),
                        );
                      }
                    },
                    child: BlocBuilder<DocumentsBloc, DocumentsState>(
                      builder: (context, docState) {
                        final remindDays = context
                            .select<AdminSettingsCubit, int>(
                              (c) => c.settings.remindExpiryBefore,
                            );
                        final alert = docState.uploaded.values.expiryAlert(
                          remindBeforeDays: remindDays,
                        );
                        if (alert.level == DocumentExpiryAlertLevel.none) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: AppSpacing.md.bPadding,
                          child: DocumentExpiryBanner(
                            alert: alert,
                            onTap: () => context.push(
                              BodyGuardProfileScreen.documentsLocation,
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  BlocBuilder<AuthBloc, AuthState>(
                    builder: (context, auth) {
                      final user = auth.user;
                      // Saved per account; older rows can hang off the guard.
                      final days =
                          auth.guardProfile?.availabilities ??
                          user?.availabilities;
                      if (user == null ||
                          days == null ||
                          !days.hasNoWorkingDay) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding:
                            context.horizontalEdgeInsets +
                            AppSpacing.md.bPadding,
                        child: AvailabilityNotSetBanner(
                          onTap: () => context.push(
                            BodyGuardProfileScreen.availabilityLocation,
                          ),
                        ),
                      );
                    },
                  ),

                  // ---------------------------------------------------------------
                  // 1. Overview Metric Cards (Earnings, Bookings, Rating)
                  // ---------------------------------------------------------------
                  _buildMetricCards(context),
                  AppSpacing.xl.h,

                  // ---------------------------------------------------------------
                  // 2. Latest Bookings Section Header
                  // ---------------------------------------------------------------
                  Padding(
                    padding: context.horizontalEdgeInsets,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.l10n.latestBookings,
                          style: context.textTheme.labelMedium
                              ?.bold()
                              .copyWith(letterSpacing: 1.2)
                              .colour(context.colors.onSurfaceVariant),
                        ),
                        AppButton(
                          text: context.l10n.viewAll,
                          type: ButtonType.text,
                          size: ButtonSize.small,
                          onPressed: () => context.jumpToNavTab(1),
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.xs.h,

                  // ---------------------------------------------------------------
                  // 3. Latest Bookings Feed using AppPagination.list
                  // ---------------------------------------------------------------
                  AppPagination<BookingModel>.list(
                    controller: _bookingsPaginationController,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    enablePullToRefresh: false,
                    padding: context.horizontalEdgeInsets,
                    initialLoaderBuilder: (_) => const BookingListSkeleton(
                      itemCount: AppConstants.homePreviewLimit,
                      role: UserRole.guard,
                    ),
                    separatorBuilder: (context, index) => AppSpacing.md.h,
                    emptyBuilder: (context) => Center(
                      child: Padding(
                        padding: AppSpacing.lg.allPadding,
                        child: Text(
                          context.l10n.noBookingsAvailable,
                          style: context.textTheme.bodySmall?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    itemBuilder: (context, booking, index) {
                      return BookingCard(
                        booking: booking,
                        role: UserRole.guard,
                        onTap: () => _openBookingDetails(booking),
                        onAccept: () =>
                            BookingActionHelper.acceptBooking(context, booking),
                        onReject: () =>
                            BookingActionHelper.rejectBooking(context, booking),
                        onChat: () =>
                            BookingActionHelper.openChat(context, booking),
                      );
                    },
                  ),
                  AppSpacing.xl.h,

                  // ---------------------------------------------------------------
                  // 4. Transaction History Section Header
                  // ---------------------------------------------------------------
                  Padding(
                    padding: context.horizontalEdgeInsets,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.l10n.transactionHistoryCaps,
                          style: context.textTheme.labelMedium
                              ?.bold()
                              .copyWith(letterSpacing: 1.2)
                              .colour(context.colors.onSurfaceVariant),
                        ),
                        AppButton(
                          text: context.l10n.viewAll,
                          type: ButtonType.text,
                          size: ButtonSize.small,
                          onPressed: () => context.push(MyWalletScreen.route),
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.xs.h,

                  // ---------------------------------------------------------------
                  // 5. Transaction History Feed using AppPagination.list
                  // ---------------------------------------------------------------
                  AppPagination<TransactionModel>.list(
                    controller: _transactionsPaginationController,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding:
                        context.horizontalEdgeInsets + AppSpacing.xxl.bPadding,
                    separatorBuilder: (context, index) => AppSpacing.md.h,
                    initialLoaderBuilder: (_) => Skeletonizer(
                      enabled: true,
                      child: Column(
                        children: [
                          for (final tx in transactionFixtures.take(3)) ...[
                            TransactionCard.card(transaction: tx),
                            AppSpacing.md.h,
                          ],
                        ],
                      ),
                    ),
                    emptyBuilder: (context) => Center(
                      child: Padding(
                        padding: AppSpacing.lg.allPadding,
                        child: Text(
                          context.l10n.noRecentTransactions,
                          style: context.textTheme.bodySmall?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    itemBuilder: (context, transaction, index) {
                      return TransactionCard.card(
                        transaction: transaction,
                        onTap: () => context.push(MyWalletScreen.route),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // SUBCOMPONENTS
  // ===========================================================================

  Widget _buildAppBarTitle(BuildContext context) {
    return BlocBuilder<AuthBloc, AuthState>(
      builder: (context, state) {
        final guardName = state.user?.name.isNotEmpty == true
            ? state.user!.name
            : (state.user?.bodyguard?.name.isNotEmpty == true
                  ? state.user!.bodyguard!.name
                  : 'Bodyguard');
        final avatar =
            state.user?.profileImageUrl ??
            state.user?.bodyguard?.profileImageUrl ??
            '';

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: () => context.go(ProfileScreen.route),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: context.colors.primary, width: 1.5),
                ),
                child: AppImage.auto(
                  source: avatar.isNotEmpty
                      ? avatar
                      : Assets.images.profilePicture2.path,
                  width: 36,
                  height: 36,
                  shape: BoxShape.circle,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            AppSpacing.sm.w,
            Flexible(
              child: Text(
                guardName.isNotEmpty ? 'Hello, $guardName' : 'Dashboard',
                style: context.textTheme.titleLarge?.bold(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetricCards(BuildContext context) {
    return Padding(
      padding: context.horizontalEdgeInsets,
      child: Row(
        children: [
          // Earnings Card: the wallet balance
          Expanded(
            child: WrapperCard(
              onTap: () => context.push(MyWalletScreen.route),
              padding: AppSpacing.lg.allPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.earnings,
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                  AppSpacing.xs.h,
                  BlocBuilder<WalletBalanceCubit, ApiState<double>>(
                    builder: (context, state) => Text(
                      state.dataOrNull?.toUsd ?? '--',
                      style: context.textTheme.titleMedium?.bold().colour(
                        context.colors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AppSpacing.sm.w,

          // Bookings Card: accepted and finished bookings
          Expanded(
            child: WrapperCard(
              onTap: () => context.go(BookingListingScreen.route),
              padding: AppSpacing.lg.allPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.navBookings,
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                  AppSpacing.xs.h,
                  BlocBuilder<BookingCountBloc, ApiState<int>>(
                    builder: (context, state) => Text(
                      state.dataOrNull?.toString() ?? '--',
                      style: context.textTheme.titleMedium?.bold(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AppSpacing.sm.w,

          // Rating Card: the guard's average rating from their reviews
          Expanded(
            child: WrapperCard(
              padding: AppSpacing.lg.allPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.rating,
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                  AppSpacing.xs.h,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        context
                            .select<AuthBloc, double>(
                              (bloc) => bloc.state.user?.bodyguard?.rating ?? 0,
                            )
                            .toStringAsFixed(1),
                        style: context.textTheme.titleMedium?.bold(),
                      ),
                      AppSpacing.xxs.w,
                      Icon(
                        Icons.star_rounded,
                        size: AppSizes.iconSm,
                        color: context.colors.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
