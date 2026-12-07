import 'dart:async';

import '/core/extensions/localization.extension.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_constants.dart';
import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/extensions/user_document.extension.dart';
import '/core/state/api_state.dart';
import '/features/promotions/promotions.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/booking/booking.dart';
import '/features/booking/presentation/widgets/booking_action_helper.dart';
import '/features/booking/presentation/widgets/booking_list_skeleton.dart';
import '/features/company/presentation/screens/company_documents.screen.dart';
import '/features/documents/documents.dart';
import '/features/settings/settings.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/models/record_owner.model.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/shared/widgets/pagination/pagination.state.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/sections/document_expiry_banner.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '/features/chat/presentation/screens/chat.screen.dart';
import '/core/extensions/company.extension.dart';

/// Company operational dashboard / home screen presenting:
/// - Company header profile in [AppAppBar]
/// - Operative & booking overview cards in [WrapperCard]
/// - Latest bookings section with live search and paginated feed using [AppPagination] and [BookingCard]
/// - My bodyguards roster section with paginated feed using [AppPagination] and [BodyGuardCard]
class CompanyHomeScreen extends StatelessWidget {
  /// Shared `/home` route: one shell tab whose builder in `app_router.dart`
  /// shows the customer, company or bodyguard home based on the session role.
  static const route = '/home';

  const CompanyHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthBloc>().state.user;
    final userId = user?.id ?? '';
    final companyId = user?.company?.id;

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<CompanyBodyguardsBloc>(
            param1: userId,
            param2: AppConstants.homePreviewLimit,
          )..add(const PaginationLoadRequested()),
        ),
        BlocProvider(
          create: (_) => sl<BookingsBloc>(
            param1: BookingFilters(companyId: companyId),
            param2: AppConstants.homePreviewLimit,
          )..add(const PaginationLoadRequested()),
        ),
        BlocProvider(create: (_) => sl<BookingActionCubit>()),
        BlocProvider(
          create: (_) => sl<DocumentsBloc>(
            param1: AccountOwner(userId),
            param2: UserRole.company,
          )..add(const DocumentsStarted()),
        ),
      ],
      child: const _CompanyHomeView(),
    );
  }
}

class _CompanyHomeView extends StatefulWidget {
  const _CompanyHomeView();

  @override
  State<_CompanyHomeView> createState() => _CompanyHomeViewState();
}

class _CompanyHomeViewState extends State<_CompanyHomeView> {
  final _bookingSearchController = TextEditingController();
  Timer? _searchDebounce;

  late final PaginationController<BookingModel> _bookingsPaginationController;
  late final PaginationController<BodyGuardModel>
  _bodyguardsPaginationController;
  String? _pendingDeletedName;

  @override
  void initState() {
    super.initState();

    final bookingsBloc = context.read<BookingsBloc>();
    _bookingsPaginationController = PaginationController<BookingModel>(
      initialState: _bookingPreview(bookingsBloc.state.pagination),
      onRefresh: () async => bookingsBloc.add(const PaginationLoadRequested()),
    );
    _bookingSearchController.addListener(_onBookingSearchChanged);

    final bloc = context.read<CompanyBodyguardsBloc>();
    _bodyguardsPaginationController = PaginationController<BodyGuardModel>(
      initialState: _rosterPreview(bloc.state.pagination),
      onRefresh: () async => bloc.add(const PaginationLoadRequested()),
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

  PaginationState<BodyGuardModel> _rosterPreview(
    PaginationState<BodyGuardModel> state,
  ) {
    return state.copyWith(
      items: state.items.take(AppConstants.homePreviewLimit).toList(),
      explicitIsLastPage: true,
    );
  }

  void _onBookingSearchChanged() {
    final term = _bookingSearchController.text.trim();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(AppDurations.slow, () {
      if (!mounted) return;
      context.read<BookingsBloc>().add(PaginationSearchChanged(term));
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _bookingSearchController.dispose();
    _bookingsPaginationController.dispose();
    _bodyguardsPaginationController.dispose();
    super.dispose();
  }

  // ── Clickflow Handlers ─────────────────────────────────────────────────────

  Future<void> _openBookingDetails(BookingModel booking) async {
    final didMutate = await context.push<bool>(
      BookingDetailScreen.routeFor(booking.id),
    );
    if (didMutate == true && mounted) {
      context.read<BookingsBloc>().add(const PaginationLoadRequested());
    }
  }

  void _handleChatBooking(BookingModel booking) {
    context.push(ChatScreen.route);
  }

  void _handleShareLocation(BookingModel booking) {
    AppSnackbar.info(context.l10n.liveSharingComingSoon);
  }

  Future<void> _handleEditBodyguard(BodyGuardModel bodyguard) async {
    if (bodyguard.verificationStatus == UserStatus.active) {
      await context.push(BodyGuardProfileScreen.route, extra: bodyguard);
    } else {
      await context.push(
        BodyGuardCompleteProfileScreen.route,
        extra: bodyguard,
      );
    }
    if (mounted) {
      context.read<CompanyBodyguardsBloc>().add(
        const PaginationLoadRequested(),
      );
    }
  }

  Future<void> _handleViewAllBodyguards() async {
    await context.push(CompanyBodyguardsScreen.route);
    // Bodyguards may have been added, edited or removed there.
    if (mounted) {
      context.read<CompanyBodyguardsBloc>().add(
        const PaginationLoadRequested(),
      );
    }
  }

  Future<void> _handleDeleteBodyguard(BodyGuardModel bodyguard) async {
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: bodyguard.name,
    );
    if (result?.action != PopupAction.confirm || !mounted) return;
    _pendingDeletedName = bodyguard.name;
    context.read<CompanyBodyguardsBloc>().add(
      CompanyBodyguardDeleted(bodyguard),
    );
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
        BlocListener<CompanyBodyguardsBloc, CompanyBodyguardsState>(
          listenWhen: (previous, current) =>
              previous.pagination != current.pagination,
          listener: (context, state) => _bodyguardsPaginationController
              .updateState(_rosterPreview(state.pagination)),
        ),
        BlocListener<CompanyBodyguardsBloc, CompanyBodyguardsState>(
          listenWhen: (previous, current) =>
              previous.actionStatus != current.actionStatus,
          listener: (context, state) {
            if (state.actionStatus.isSuccess) {
              final name = _pendingDeletedName;
              _pendingDeletedName = null;
              if (name != null) {
                AppSnackbar.success('$name removed.');
              }
              // Pull the next bodyguard into the preview.
              context.read<CompanyBodyguardsBloc>().add(
                const PaginationLoadRequested(),
              );
            } else if (state.actionStatus.isFailure) {
              _pendingDeletedName = null;
              AppSnackbar.error(
                context.apiErrorText(
                  state.actionStatus.errorOrNull,
                  fallback: state.actionStatus.errorMessageOrNull,
                ),
              );
            }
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
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              context.read<BookingsBloc>().add(const PaginationLoadRequested());
              context.read<CompanyBodyguardsBloc>().add(
                const PaginationLoadRequested(),
              );
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSpacing.xlg.h,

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
                            onTap: () =>
                                context.push(CompanyDocumentsScreen.route),
                          ),
                        );
                      },
                    ),
                  ),

                  // ---------------------------------------------------------------
                  // 1. Upper Overview Cards (Bodyguard & Bookings) in WrapperCard
                  // ---------------------------------------------------------------
                  _buildUpperOverviewCards(context),
                  AppSpacing.md.h,
                  Padding(
                    padding: context.horizontalEdgeInsets,
                    child: WrapperCard(
                      iconData: Icons.campaign_outlined,
                      title: context.l10n.promoteYourCompany,
                      action: Icon(
                        Icons.chevron_right_rounded,
                        color: context.colors.primary,
                      ),
                      onTap: () => context.push(PromotionsScreen.route),
                      child: Text(
                        context.l10n.promoteYourCompanyHint,
                        style: context.textTheme.bodySmall?.colour(
                          context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  AppSpacing.xl.h,

                  // ---------------------------------------------------------------
                  // 2. Latest Booking Section Header
                  // ---------------------------------------------------------------
                  Padding(
                    padding: context.horizontalEdgeInsets,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.l10n.latestBooking,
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
                  // 3. Search Bar (referencing Booking Screen)
                  // ---------------------------------------------------------------
                  Padding(
                    padding: context.horizontalEdgeInsets,
                    child: AppTextField.search(
                      controller: _bookingSearchController,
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

                  // ---------------------------------------------------------------
                  // 4. Latest Bookings Feed using AppPagination.list
                  // ---------------------------------------------------------------
                  AppPagination<BookingModel>.list(
                    controller: _bookingsPaginationController,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    enablePullToRefresh: false,
                    padding: context.horizontalEdgeInsets,
                    initialLoaderBuilder: (_) => const BookingListSkeleton(
                      itemCount: AppConstants.homePreviewLimit,
                      role: UserRole.company,
                    ),
                    separatorBuilder: (context, index) => AppSpacing.md.h,
                    emptyBuilder: (context) => Center(
                      child: Padding(
                        padding: AppSpacing.lg.allPadding,
                        child: Text(
                          context.l10n.noMatchingBookingsFound,
                          style: context.textTheme.bodySmall?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    itemBuilder: (context, booking, index) {
                      return BookingCard(
                        booking: booking,
                        role: UserRole.company,
                        onTap: () => _openBookingDetails(booking),
                        onAccept: () =>
                            BookingActionHelper.acceptBooking(context, booking),
                        onReject: () =>
                            BookingActionHelper.rejectBooking(context, booking),
                        onChat: () => _handleChatBooking(booking),
                        onShareLocation: () => _handleShareLocation(booking),
                      );
                    },
                  ),
                  AppSpacing.xl.h,

                  // ---------------------------------------------------------------
                  // 5. My Bodyguards Section Header
                  // ---------------------------------------------------------------
                  Padding(
                    padding: context.horizontalEdgeInsets,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.l10n.myBodyguards,
                          style: context.textTheme.labelMedium
                              ?.bold()
                              .copyWith(letterSpacing: 1.2)
                              .colour(context.colors.onSurfaceVariant),
                        ),
                        AppButton(
                          text: context.l10n.viewAll,
                          type: ButtonType.text,
                          size: ButtonSize.small,
                          onPressed: _handleViewAllBodyguards,
                        ),
                      ],
                    ),
                  ),
                  AppSpacing.sm.h,

                  // ---------------------------------------------------------------
                  // 6. My Bodyguards Feed using AppPagination.list
                  // ---------------------------------------------------------------
                  AppPagination<BodyGuardModel>.list(
                    controller: _bodyguardsPaginationController,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding:
                        context.horizontalEdgeInsets + AppSpacing.xxl.bPadding,
                    separatorBuilder: (context, index) => AppSpacing.md.h,
                    initialLoaderBuilder: (context) =>
                        const BodyGuardListSkeleton(
                          itemCount: AppConstants.homePreviewLimit,
                        ),
                    emptyBuilder: (context) => Center(
                      child: Padding(
                        padding: AppSpacing.lg.allPadding,
                        child: Text(
                          context.l10n.noBodyguardsFoundPeriod,
                          style: context.textTheme.bodySmall?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    itemBuilder: (context, guard, index) {
                      return BodyGuardCard(
                        bodyguard: guard,
                        onTap: () {
                          context.push(GuardDetailScreen.route, extra: guard);
                        },
                        onEdit: () => _handleEditBodyguard(guard),
                        onDelete: () => _handleDeleteBodyguard(guard),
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
        final user = state.user;
        final company = user?.company;
        final companyName =
            company?.displayName ?? user?.name ?? context.l10n.securityCompany;
        final logoUrl = user?.profileImageUrl ?? '';
        final initials = companyName.isNotEmpty
            ? companyName.getInitials()
            : 'CO';
        final rating = (company?.rating ?? 0.0).toStringAsFixed(1);
        final companyType = company?.companyType != null
            ? company!.companyType!.label(context.l10n)
            : 'Agency';

        return GestureDetector(
          onTap: () => context.go(ProfileScreen.route),
          behavior: HitTestBehavior.opaque,
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  QuickContainer(
                    shape: QuickContainerShape.circle,
                    w: 48,
                    h: 48,
                    color: context.colors.surfaceContainerHigh,
                    border: Border.all(
                      color: context.colors.primary,
                      width: 1.5,
                    ),
                    alignment: Alignment.center,
                    clipBehavior: Clip.antiAlias,
                    child: logoUrl.isNotEmpty
                        ? AppImage.auto(
                            source: logoUrl,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                          )
                        : Text(
                            initials,
                            style: context.textTheme.titleSmall?.bold().colour(
                              context.colors.primary,
                            ),
                          ),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: QuickContainer(
                      shape: QuickContainerShape.circle,
                      color: context.colors.surface,
                      p: 1.5,
                      child: QuickContainer(
                        shape: QuickContainerShape.circle,
                        color: context.colors.success,
                        w: 8,
                        h: 8,
                      ),
                    ),
                  ),
                ],
              ),
              AppSpacing.md.w,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            companyName,
                            style: context.textTheme.titleMedium
                                ?.medium()
                                .increaseLetterSpacing(1),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        AppSpacing.xxs.w,
                        Icon(
                          Icons.shield_rounded,
                          size: AppSizes.iconXs,
                          color: context.colors.primary,
                        ),
                      ],
                    ),
                    AppSpacing.xxs.h,
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: AppSizes.iconXs,
                          color: context.colors.primary,
                        ),
                        AppSpacing.xs.w,
                        Text(rating, style: context.textTheme.labelSmall),
                        Text(
                          '  •  ',
                          style: context.textTheme.labelLarge?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            companyType,
                            style: context.textTheme.labelSmall
                                ?.regular()
                                .colour(context.colors.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUpperOverviewCards(BuildContext context) {
    return Padding(
      padding: context.horizontalEdgeInsets,
      child: Row(
        children: [
          Expanded(
            child: WrapperCard(
              onTap: _handleViewAllBodyguards,
              padding: AppSpacing.xlg.allPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.bodyguard,
                    style: context.textTheme.titleMedium?.semiBold(),
                  ),
                  AppSpacing.xs.h,
                  Builder(
                    builder: (context) {
                      final activeGuards = context.select<AuthBloc, int>(
                        (bloc) => bloc.state.user?.company?.activeGuards ?? 0,
                      );
                      return Text(
                        '$activeGuards Active Operatives',
                        style: context.textTheme.labelSmall?.regular().colour(
                          context.colors.onSurfaceVariant,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          AppSpacing.md.w,
          Expanded(
            child: WrapperCard(
              onTap: () => context.go(BookingListingScreen.route),
              padding: AppSpacing.xlg.allPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.navBookings,
                    style: context.textTheme.titleMedium?.semiBold(),
                  ),
                  AppSpacing.xs.h,
                  Text(
                    context.l10n.directEliteSecurity,
                    style: context.textTheme.labelSmall?.regular().colour(
                      context.colors.onSurfaceVariant,
                    ),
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
