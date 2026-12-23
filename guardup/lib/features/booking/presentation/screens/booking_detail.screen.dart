import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';
import 'package:share_plus/share_plus.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/timezone.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/services/launcher/app_launcher.service.dart';
import '/core/state/api_state.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/company/company.dart';
import '/features/rating_and_reviews/rating_and_reviews.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/misc/skeleton_effect.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../bloc/booking_action/booking_action_cubit.dart';
import '../../bloc/booking_details/booking_details_cubit.dart';
import '../../bloc/location_share_link/location_share_link_cubit.dart';
import '../../bloc/location_view_link/location_view_link_cubit.dart';
import '../../bloc/shared_location/shared_location_cubit.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/fixtures/booking.fixtures.dart';
import '../../data/models/billing_window.model.dart';
import '../../data/models/booking.model.dart';
import '/core/extensions/booking.extension.dart';
import '../../data/models/booking_slot.model.dart';
import '../widgets/booking_action_helper.dart';
import '../widgets/booking_location_banner.widget.dart';
import '../widgets/booking_review_card.widget.dart';
import '../widgets/guard_location_link.widget.dart';
import '../widgets/range_billing_sheet.widget.dart';
import '../widgets/shared_location_scope.widget.dart';

/// Screen fetching and displaying full details of a booking by [bookingId]:
/// status, customer, bodyguard(s), company (if applicable), slots, location,
/// and payment summary.
class BookingDetailScreen extends StatelessWidget {
  static const route = '/booking-detail/:id';
  static String routeFor(String id) => '/booking-detail/$id';

  const BookingDetailScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<BookingDetailsCubit>()..load(bookingId)),
        BlocProvider(create: (_) => sl<BookingActionCubit>()),
        BlocProvider(create: (_) => sl<LocationShareLinkCubit>()),
        BlocProvider(create: (_) => sl<LocationViewLinkCubit>()),
      ],
      child: _BookingDetailView(bookingId: bookingId),
    );
  }
}

class _BookingDetailView extends StatefulWidget {
  const _BookingDetailView({required this.bookingId});

  final String bookingId;

  @override
  State<_BookingDetailView> createState() => _BookingDetailViewState();
}

class _BookingDetailViewState extends State<_BookingDetailView> {
  bool _didMutate = false;

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final isCustomer = authState.role == UserRole.customer;
    final currentUserId = authState.user?.id;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.pop(_didMutate);
      },
      child: SharedLocationScope(
        onChanged: () {
          _didMutate = true;
          context.read<BookingDetailsCubit>().load(widget.bookingId);
        },
        child: MultiBlocListener(
          listeners: [
            BlocListener<LocationShareLinkCubit, ApiState<GuardShareLink>>(
              listener: (context, linkState) {
                final link = linkState.dataOrNull;
                if (linkState.isSuccess && link != null) {
                  final number = context
                      .read<BookingDetailsCubit>()
                      .state
                      .dataOrNull
                      ?.bookingNumber;
                  SharePlus.instance.share(
                    ShareParams(
                      text: context.l10n.shareLocationLinkMessage(
                        number ?? '',
                        link.url,
                      ),
                    ),
                  );
                } else if (linkState.isFailure) {
                  AppSnackbar.error(
                    context.apiErrorText(
                      linkState.errorOrNull,
                      fallback: linkState.errorMessageOrNull,
                    ),
                  );
                }
              },
            ),
            BlocListener<LocationViewLinkCubit, ApiState<LocationViewLink>>(
              listener: (context, linkState) {
                final link = linkState.dataOrNull;
                if (linkState.isSuccess && link != null) {
                  final details = context.read<BookingDetailsCubit>();
                  final booking = details.state.dataOrNull;
                  final url = link.url;
                  if (url == null) {
                    AppSnackbar.success(context.l10n.familyLinkStopped);
                  } else {
                    SharePlus.instance.share(
                      ShareParams(
                        text: context.l10n.familyLinkShareMessage(url),
                      ),
                    );
                  }
                  // Only a new or a stopped link changes the booking.
                  if (url == null || booking?.locationViewToken == null) {
                    _didMutate = true;
                    details.load(widget.bookingId);
                  }
                } else if (linkState.isFailure) {
                  AppSnackbar.error(
                    context.apiErrorText(
                      linkState.errorOrNull,
                      fallback: linkState.errorMessageOrNull,
                    ),
                  );
                }
              },
            ),
            BlocListener<BookingActionCubit, ApiState<BookingModel>>(
              listener: (context, actionState) {
                if (actionState.isSuccess) {
                  _didMutate = true;
                  final updated = actionState.dataOrNull;
                  if (updated != null) {
                    BookingActionHelper.showStatusSuccessSnackbar(
                      context,
                      updated.status,
                    );
                  }
                  context.read<BookingDetailsCubit>().load(widget.bookingId);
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
          ],
          child: BlocBuilder<BookingDetailsCubit, ApiState<BookingModel>>(
            builder: (context, state) {
              final booking = state.dataOrNull;

              return Scaffold(
                backgroundColor: context.colors.transparent,
                appBar: AppAppBar.transparent(
                  title: context.l10n.bookingDetails,
                  fontSize: 14,
                  showBackIcon: true,
                  onBackTap: () => context.pop(_didMutate),
                ),
                bottomNavigationBar: (state.isLoading || booking == null)
                    ? null
                    : _buildBottomActions(
                        context,
                        booking: booking,
                        isCustomer: isCustomer,
                        currentUserId: currentUserId,
                      ),
                body: SafeArea(
                  child: Builder(
                    builder: (context) {
                      if (state.isLoading) {
                        return Skeletonizer(
                          effect: SkeletonEffect.adaptiveShimmer(context),
                          enabled: true,
                          child: _buildDetailBody(
                            context,
                            bookingFixtures.first,
                          ),
                        );
                      }
                      if (state.isFailure) {
                        return AppStateView.error(
                          message: context.apiErrorText(
                            state.errorOrNull,
                            fallback: state.errorMessageOrNull,
                          ),
                          actionText: context.l10n.retry,
                          onAction: () => context
                              .read<BookingDetailsCubit>()
                              .load(widget.bookingId),
                        );
                      }
                      if (booking == null) {
                        return AppStateView.empty(
                          actionText: context.l10n.retry,
                          onAction: () => context
                              .read<BookingDetailsCubit>()
                              .load(widget.bookingId),
                        );
                      }

                      return _buildDetailBody(context, booking);
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  bool _isCustomer(BuildContext context) =>
      context.read<AuthBloc>().state.sessionRole == UserRole.customer;

  double _displayTotal(BuildContext context, BookingModel booking) =>
      _isCustomer(context)
      ? booking.totalAmount
      : (booking.totalAmount -
                booking.taxAmount +
                booking.discountAmount -
                booking.platformCommissionAmount)
            .clamp(0.0, double.infinity);

  List<BookingSlotModel> _uniqueSlots(List<BookingSlotModel> slots) {
    final seen = <String>{};
    final unique = <BookingSlotModel>[];
    for (final slot in slots) {
      final key =
          '${slot.startDate.year}-${slot.startDate.month}-${slot.startDate.day}|'
          '${slot.endDate.year}-${slot.endDate.month}-${slot.endDate.day}|'
          '${slot.startTime.hour}:${slot.startTime.minute}|'
          '${slot.endTime.hour}:${slot.endTime.minute}';
      if (seen.add(key)) {
        unique.add(slot);
      }
    }
    return unique;
  }

  Widget _buildDetailBody(BuildContext context, BookingModel booking) {
    final isCustomer = _isCustomer(context);
    final guards = booking.bodyguards ?? const <BodyGuardModel>[];
    final slots = _uniqueSlots(booking.slots ?? const <BookingSlotModel>[]);

    return SingleChildScrollView(
      padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeaderHeroCard(context, booking),
          if (booking.status == BookingStatus.rejected &&
              (booking.rejectionReason?.isNotEmpty ?? false)) ...[
            AppSpacing.lg.h,
            _buildReasonCard(
              context,
              title: context.l10n.rejectionReason,
              reason: booking.rejectionReason!,
              icon: Icons.block_rounded,
            ),
          ],
          if (BookingLocationBanner.isVisible(
            booking,
            isCustomer: isCustomer,
          )) ...[
            AppSpacing.lg.h,
            BookingLocationBanner(
              booking: booking,
              isCustomer: isCustomer,
              isLoading:
                  context.select<SharedLocationCubit, bool>(
                    (cubit) => cubit.state.isLoading,
                  ) ||
                  context.select<LocationViewLinkCubit, bool>(
                    (cubit) => cubit.state.isLoading,
                  ),
              onApprove: () =>
                  BookingActionHelper.approveLocation(context, booking),
              onReject: () =>
                  BookingActionHelper.rejectLocation(context, booking),
              onPause: () =>
                  BookingActionHelper.pauseLocation(context, booking),
              onShareWithFamily: () =>
                  BookingActionHelper.shareWithFamily(context, booking),
              onStopFamilyLink: () =>
                  BookingActionHelper.stopFamilyLink(context, booking),
            ),
          ],
          if (booking.status == BookingStatus.cancelled &&
              (booking.cancellationReason?.isNotEmpty ?? false)) ...[
            AppSpacing.lg.h,
            _buildReasonCard(
              context,
              title: context.l10n.cancellationReason,
              reason: booking.cancellationReason!,
              icon: Icons.event_busy_rounded,
            ),
          ],
          AppSpacing.lg.h,
          _buildSlotsCard(context, booking, slots),
          AppSpacing.lg.h,
          if ((booking.address?.isNotEmpty ?? false) ||
              (booking.latitude != null && booking.longitude != null) ||
              (booking.specialInstructions?.isNotEmpty ?? false)) ...[
            _buildLocationCard(context, booking),
            AppSpacing.lg.h,
          ],
          if (guards.isNotEmpty) ...[
            _buildGuardsCard(context, booking, guards),
            AppSpacing.lg.h,
          ],
          if (booking.review != null) ...[
            BookingReviewCard(review: booking.review!),
            AppSpacing.lg.h,
          ],

          _buildCustomerCard(context, booking),
          if (booking.company != null) ...[
            AppSpacing.lg.h,
            _buildCompanyCard(context, booking.company!),
          ],
          AppSpacing.lg.h,
          _buildPaymentSummaryCard(context, booking),
          AppSpacing.xxl.h,
        ],
      ),
    );
  }

  Widget? _buildBottomActions(
    BuildContext context, {
    required BookingModel booking,
    required bool isCustomer,
    required String? currentUserId,
  }) {
    if (booking.status == BookingStatus.cancelled ||
        booking.status == BookingStatus.rejected) {
      return null;
    }

    return BlocBuilder<BookingActionCubit, ApiState<BookingModel>>(
      builder: (context, actionState) {
        final isUpdating = actionState.isLoading;

        Widget? content;
        if (isCustomer) {
          content = _buildCustomerActions(
            context,
            booking: booking,
            currentUserId: currentUserId,
            isUpdating: isUpdating,
          );
        } else {
          content = _buildProviderActions(
            context,
            booking: booking,
            currentUserId: currentUserId,
            isUpdating: isUpdating,
          );
        }

        if (content == null) return const SizedBox.shrink();

        return SafeArea(
          top: false,
          child: Padding(
            padding:
                context.horizontalEdgeInsets +
                const EdgeInsets.only(
                  top: AppSpacing.sm,
                  bottom: AppSpacing.md,
                ),
            child: content,
          ),
        );
      },
    );
  }

  Widget? _buildCustomerActions(
    BuildContext context, {
    required BookingModel booking,
    required String? currentUserId,
    required bool isUpdating,
  }) {
    switch (booking.status) {
      case BookingStatus.pending:
        return AppButton(
          text: context.l10n.cancelRequest,
          type: ButtonType.secondaryPrimary,
          isLoading: isUpdating,
          onPressed: () => BookingActionHelper.cancelBooking(
            context,
            booking,
            currentUserId: currentUserId,
          ),
        );
      case BookingStatus.completed:
        return _buildCompletedCustomerActions(context, booking);
      case BookingStatus.confirmed:
        if (booking.isCompleted) {
          return _buildCompletedCustomerActions(context, booking);
        }
        return Row(
          children: [
            Expanded(
              flex: 3,
              child: AppButton(
                text: context.l10n.trackLiveLocation,
                type: ButtonType.primary,
                trailing: Icon(
                  Icons.arrow_forward_rounded,
                  size: AppSizes.iconSm,
                  color: context.colors.onPrimary,
                ),
                isLoading: context.select<SharedLocationCubit, bool>(
                  (cubit) => cubit.state.isLoading,
                ),
                onPressed: () =>
                    BookingActionHelper.trackLocation(context, booking),
              ),
            ),
            AppSpacing.md.w,
            Expanded(
              flex: 2,
              child: AppButton(
                text: context.l10n.navChat,
                type: ButtonType.secondaryOff,
                onPressed: () => BookingActionHelper.openChat(context, booking),
              ),
            ),
          ],
        );
      case BookingStatus.paymentPending:
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
      case BookingStatus.expired:
        return null;
    }
  }

  Widget _buildCompletedCustomerActions(
    BuildContext context,
    BookingModel booking,
  ) {
    // Rate & Review only until the booking has been reviewed; the review
    // itself is shown in the details above.
    final isReviewed = booking.review != null;

    return Row(
      children: [
        if (!isReviewed) ...[
          Expanded(
            flex: 3,
            child: AppButton(
              text: context.l10n.rateReview,
              type: ButtonType.primary,
              trailing: Icon(
                Icons.arrow_forward_rounded,
                size: AppSizes.iconSm,
                color: context.colors.onPrimary,
              ),
              onPressed: () => BookingActionHelper.rateAndReview(
                context,
                booking,
                onReviewed: () {
                  // The list behind this screen shows the review too.
                  _didMutate = true;
                  context.read<BookingDetailsCubit>().load(widget.bookingId);
                },
              ),
            ),
          ),
          AppSpacing.md.w,
        ],
        Expanded(
          flex: 2,
          child: AppButton(
            text: context.l10n.bookAgain,
            type: ButtonType.secondaryOff,
            onPressed: () => BookingActionHelper.bookAgain(context, booking),
          ),
        ),
      ],
    );
  }

  Widget? _buildProviderActions(
    BuildContext context, {
    required BookingModel booking,
    required String? currentUserId,
    required bool isUpdating,
  }) {
    switch (booking.status) {
      case BookingStatus.pending:
        return Row(
          children: [
            Expanded(
              child: AppButton(
                text: context.l10n.acceptRequest,
                type: ButtonType.primary,
                isLoading: isUpdating,
                onPressed: () =>
                    BookingActionHelper.acceptBooking(context, booking),
              ),
            ),
            AppSpacing.md.w,
            Expanded(
              child: AppButton(
                text: context.l10n.reject,
                type: ButtonType.danger,
                isLoading: isUpdating,
                onPressed: () =>
                    BookingActionHelper.rejectBooking(context, booking),
              ),
            ),
          ],
        );
      case BookingStatus.confirmed:
        return AppButton(
          text: context.l10n.navChat,
          type: ButtonType.primary,
          onPressed: () => BookingActionHelper.openChat(context, booking),
        );
      case BookingStatus.paymentPending:
      case BookingStatus.completed:
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
      case BookingStatus.expired:
        return null;
    }
  }

  Widget _buildReasonCard(
    BuildContext context, {
    required String title,
    required String reason,
    required IconData icon,
  }) {
    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.md,
      radius: AppRadius.lg,
      color: context.colors.error.withValues(alpha: 0.08),
      borderColor: context.colors.error.withValues(alpha: 0.4),
      borderWidth: 1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppSizes.iconMd, color: context.colors.error),
          AppSpacing.smd.w,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.textTheme.labelMedium?.bold().colour(
                    context.colors.error,
                  ),
                ),
                AppSpacing.xxs.h,
                Text(
                  reason,
                  style: context.textTheme.bodySmall?.colour(
                    context.colors.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderHeroCard(BuildContext context, BookingModel booking) {
    final status = booking.status;

    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.lg,
      radius: AppRadius.xl,
      gradient: context.colors.surfaceGradient,
      borderColor: context.colors.primary.withValues(alpha: 0.3),
      borderWidth: 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              QuickContainer(
                px: AppSpacing.smd,
                py: AppSpacing.xs,
                radius: AppRadius.full,
                color: status.badgeBackgroundColor(context),
                borderColor: status.badgeBorderColor(context),
                borderWidth: 0.8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      status.icon,
                      size: AppSizes.iconXs,
                      color: status.badgeColor(context),
                    ),
                    AppSpacing.xs.w,
                    Text(
                      status.label,
                      style: context.textTheme.labelSmall?.semiBold().colour(
                        status.badgeColor(context),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                booking.createdAt.readableDate,
                style: context.textTheme.labelSmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          AppSpacing.md.h,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.bookingId,
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                  AppSpacing.xxs.h,
                  Row(
                    children: [
                      Text(
                        booking.bookingNumber,
                        style: context.textTheme.titleMedium?.bold().colour(
                          context.colors.primary,
                        ),
                      ),
                      AppSpacing.xs.w,
                      QuickContainer(
                        p: AppSpacing.xs,
                        radius: AppRadius.sm,
                        color: context.colors.surfaceContainer,
                        onTap: () {
                          Clipboard.setData(
                            ClipboardData(text: booking.bookingNumber),
                          );
                          AppSnackbar.success(
                            context.l10n.bookingIdCopiedToClipboard,
                          );
                        },
                        child: Icon(
                          Icons.copy_rounded,
                          size: AppSizes.iconXs,
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    context.l10n.totalAmount,
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                  AppSpacing.xxs.h,
                  Text(
                    _displayTotal(context, booking).toUsd,
                    style: context.textTheme.titleMedium?.bold().colour(
                      context.colors.onSurface,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Hours billed for [guard] in [booking], `null` when no slot says.
  int? _hoursOf(BookingModel booking, BodyGuardModel guard) {
    final slots = [
      for (final slot in booking.slots ?? const <BookingSlotModel>[])
        if (slot.bodyguardId == guard.id) slot,
    ];
    if (slots.isEmpty) return null;
    return slots.fold<double>(0, (sum, s) => sum + s.hours).round();
  }

  Widget _buildGuardsCard(
    BuildContext context,
    BookingModel booking,
    List<BodyGuardModel> guards,
  ) {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.shield_outlined,
            title: context.l10n.bodyguards.toUpperCase(),
          ),
          AppSpacing.md.h,
          for (int i = 0; i < guards.length; i++) ...[
            if (i > 0) ...[
              Divider(
                color: context.colors.outlineVariant.withValues(alpha: 0.35),
                height: AppSpacing.xl,
              ),
            ],
            InkWell(
              borderRadius: AppRadius.md.toBorderRadius,
              onTap: _isCustomer(context)
                  ? () => context.push(
                      GuardDetailScreen.route,
                      extra: GuardDetailsArgs.fromModel(
                        guards[i],
                        isCompanyView: false,
                      ),
                    )
                  : null,
              child: Row(
                children: [
                  Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      QuickContainer(
                        mb: 3,
                        mr: 3,
                        w: AppSizes.avatarSmd,
                        h: AppSizes.avatarSmd,
                        radius: AppRadius.md,
                        clipBehavior: .hardEdge,
                        borderColor: context.colors.primary.withValues(
                          alpha: 0.5,
                        ),
                        borderWidth: 0.8,
                        color: context.colors.surfaceContainer,
                        child:
                            guards[i].profileImageUrl != null &&
                                guards[i].profileImageUrl!.startsWith('http')
                            ? AppImage.network(
                                imageUrl: guards[i].profileImageUrl!,
                                fit: BoxFit.cover,
                              )
                            : Icon(
                                Icons.person_rounded,
                                size: AppSizes.iconLg,
                                color: context.colors.onSurfaceVariant,
                              ),
                      ),
                      if (guards[i].isVerified)
                        Assets.svg.verifiedShieldBadge.svg(
                          width: AppSizes.iconSm,
                          height: AppSizes.iconSm,
                        ),
                    ],
                  ),
                  AppSpacing.md.w,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          guards[i].name,
                          style: context.textTheme.titleSmall?.bold().colour(
                            context.colors.onSurface,
                          ),
                        ),
                        AppSpacing.xxs.h,
                        Row(
                          children: [
                            RatingStars(
                              rating: guards[i].rating,
                              size: AppSizes.iconXs,
                            ),
                            Text(
                              '  •  ${guards[i].experienceYears} yrs',
                              style: context.textTheme.labelSmall?.colour(
                                context.colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        if (_hoursOf(booking, guards[i]) case final hours?) ...[
                          AppSpacing.xxs.h,
                          Text(
                            context.l10n.hrsCount(hours),
                            style: context.textTheme.labelSmall
                                ?.semiBold()
                                .colour(context.colors.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text:
                              (i < booking.hourlyRates.length
                                      ? booking.hourlyRates[i]
                                      : guards[i].hourlyRate)
                                  .toUsd,
                          style: context.textTheme.titleSmall?.bold().colour(
                            context.colors.primary,
                          ),
                        ),
                        TextSpan(
                          text: context.l10n.perHourSlashSpaced,
                          style: context.textTheme.labelSmall?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (!_isCustomer(context))
              GuardLocationLink(booking: booking, guard: guards[i]),
          ],
        ],
      ),
    );
  }

  Widget _buildSlotsCard(
    BuildContext context,
    BookingModel booking,
    List<BookingSlotModel> slots,
  ) {
    final billing = billingOf(booking);
    // A booking is one stretch: the earliest start to the latest end.
    final start = slots.isEmpty
        ? null
        : slots.map((s) => s.startsAt).reduce((a, b) => a.isBefore(b) ? a : b);
    final end = slots.isEmpty
        ? null
        : slots.map((s) => s.endsAt).reduce((a, b) => a.isAfter(b) ? a : b);

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _SectionTitle(
                  icon: Icons.calendar_today_rounded,
                  title: context.l10n.dateTime,
                ),
              ),
              Text(
                context.l10n.hrsTotalCount(booking.calculatedDuration.round()),
                style: context.textTheme.labelMedium?.bold().colour(
                  context.colors.primary,
                ),
              ),
              if (billing != null) ...[
                AppSpacing.sm.w,
                RangeBillingInfoButton(
                  start: billing.start,
                  end: billing.end,
                  entries: billing.entries,
                ),
              ],
            ],
          ),
          AppSpacing.md.h,
          if (start == null || end == null)
            Text(
              context.l10n.noSlotsSelectedYet,
              style: context.textTheme.bodySmall?.colour(
                context.colors.onSurfaceVariant,
              ),
            )
          else ...[
            _SummaryRow(
              label: context.l10n.bookingStart,
              value: '${start.ddMMMMyyyy}, ${start.time12h}',
            ),
            AppSpacing.sm.h,
            _SummaryRow(
              label: context.l10n.bookingEnd,
              value: '${end.ddMMMMyyyy}, ${end.time12h}',
            ),
            // Times are the booking location's clock; say which zone it is.
            if (booking.timezone?.timezoneLabelAt(start) case final zone?) ...[
              AppSpacing.sm.h,
              _SummaryRow(label: context.l10n.bookingTimeZone, value: zone),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildLocationCard(BuildContext context, BookingModel booking) {
    final hasGps = booking.latitude != null && booking.longitude != null;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: _SectionTitle(
                  icon: Icons.location_on_outlined,
                  title: context.l10n.bookingLocation.toUpperCase(),
                ),
              ),
              if (hasGps)
                TextButton.icon(
                  onPressed: () => AppLauncher.openGoogleMaps(
                    booking.latitude!,
                    booking.longitude!,
                  ),
                  icon: Icon(
                    Icons.open_in_new_rounded,
                    size: AppSizes.iconXs,
                    color: context.colors.primary,
                  ),
                  label: Text(
                    'Google Maps',
                    style: context.textTheme.labelMedium?.semiBold().colour(
                      context.colors.primary,
                    ),
                  ),
                ),
            ],
          ),
          if (booking.address?.isNotEmpty == true) ...[
            AppSpacing.md.h,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                QuickContainer(
                  w: AppSizes.avatarSm,
                  h: AppSizes.avatarSm,
                  radius: AppRadius.sm,
                  color: context.colors.primary.withValues(alpha: 0.12),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.location_on_rounded,
                    size: AppSizes.iconSm,
                    color: context.colors.primary,
                  ),
                ),
                AppSpacing.smd.w,
                Expanded(
                  child: Text(
                    booking.address!,
                    style: context.textTheme.bodyMedium?.medium().colour(
                      context.colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (booking.specialInstructions?.isNotEmpty == true) ...[
            AppSpacing.md.h,
            QuickContainer(
              w: double.infinity,
              p: AppSpacing.sm,
              radius: AppRadius.md,
              color: context.colors.surfaceContainer,
              child: Text(
                booking.specialInstructions!,
                style: context.textTheme.bodySmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCustomerCard(BuildContext context, BookingModel booking) {
    final customer = booking.customer;
    final name = customer?.name.isNotEmpty == true
        ? customer!.name
        : context.l10n.clientAccount;

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.person_outline_rounded,
            title: context.l10n.customer.toUpperCase(),
          ),
          AppSpacing.md.h,
          Row(
            children: [
              _AvatarBox(imageUrl: customer?.profileImageUrl),
              AppSpacing.md.w,
              Expanded(
                child: Text(
                  name,
                  style: context.textTheme.titleSmall?.bold().colour(
                    context.colors.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCompanyCard(BuildContext context, CompanyModel company) {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.business_outlined,
            title: context.l10n.company.toUpperCase(),
          ),
          AppSpacing.md.h,
          InkWell(
            borderRadius: AppRadius.md.toBorderRadius,
            onTap: _isCustomer(context)
                ? () => context.push(CompanyDetailsScreen.route, extra: company)
                : null,
            child: Row(
              children: [
                QuickContainer(
                  w: AppSizes.avatarLg,
                  h: AppSizes.avatarLg,
                  radius: AppRadius.md,
                  color: context.colors.primary.withValues(alpha: 0.12),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.apartment_rounded,
                    size: AppSizes.iconLg,
                    color: context.colors.primary,
                  ),
                ),
                AppSpacing.md.w,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        company.displayName,
                        style: context.textTheme.titleSmall?.bold().colour(
                          context.colors.onSurface,
                        ),
                      ),
                      if (company.businessEmail?.isNotEmpty == true) ...[
                        AppSpacing.xxs.h,
                        Text(
                          company.businessEmail!,
                          style: context.textTheme.bodySmall?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_isCustomer(context))
                  Icon(
                    Icons.chevron_right_rounded,
                    size: AppSizes.iconMd,
                    color: context.colors.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentSummaryCard(BuildContext context, BookingModel booking) {
    final billing = billingOf(booking);
    final totalBilledHours = billing?.entries.fold<int>(
      0,
      (sum, e) => sum + e.windows.billedHours,
    );
    final isMultiGuardRange = billing != null && billing.entries.length > 1;
    final combinedRate = booking.hourlyRates.isNotEmpty
        ? booking.hourlyRates.fold<double>(0.0, (sum, r) => sum + r)
        : (booking.calculatedDuration > 0
              ? booking.subtotalAmount / booking.calculatedDuration
              : 0.0);
    final baseLabel = isMultiGuardRange
        ? '${context.l10n.baseAmount} (${totalBilledHours!} hrs)'
        : '${context.l10n.baseAmount} (${(totalBilledHours ?? booking.calculatedDuration.round())} hrs x ${combinedRate.toUsd})';
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(
            icon: Icons.receipt_long_outlined,
            title: context.l10n.paymentSummary,
          ),
          Divider(
            color: context.colors.outlineVariant.withValues(alpha: 0.4),
            height: 24,
          ),
          _SummaryRow(
            label: baseLabel,
            value: booking.subtotalAmount.toUsd,
            // How the hours were counted, for bookings that stored it.
            info: billing == null
                ? null
                : RangeBillingInfoButton(
                    start: billing.start,
                    end: billing.end,
                    entries: billing.entries,
                  ),
          ),
          if (_isCustomer(context) && booking.discountAmount > 0) ...[
            AppSpacing.sm.h,
            _SummaryRow(
              label: context.l10n.discount,
              value: '-${booking.discountAmount.toUsd}',
              valueColor: context.colors.success,
            ),
          ],
          if (_isCustomer(context) && booking.taxAmount > 0) ...[
            AppSpacing.sm.h,
            _SummaryRow(
              label: context.l10n.taxSummary(
                booking.taxPercent.toPercentageText,
              ),
              value: booking.taxAmount.toUsd,
            ),
          ],
          if (!_isCustomer(context) &&
              booking.platformCommissionAmount > 0) ...[
            AppSpacing.sm.h,
            _SummaryRow(
              label: context.l10n.platformCommissionSummary(
                booking.platformCommission.toPercentageText,
              ),
              value: '-${booking.platformCommissionAmount.toUsd}',
            ),
          ],
          Divider(
            color: context.colors.outlineVariant.withValues(alpha: 0.4),
            height: 24,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.totalAmount,
                style: context.textTheme.labelLarge?.bold().colour(
                  context.colors.onSurface,
                ),
              ),
              Text(
                _displayTotal(context, booking).toUsd,
                style: context.textTheme.titleLarge?.bold().colour(
                  context.colors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      w: double.infinity,
      p: AppSpacing.md,
      radius: AppRadius.lg,
      color: context.colors.onPrimary,
      borderColor: context.colors.borderColor.withValues(alpha: 0.5),
      borderWidth: 1,
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppSizes.iconSm, color: context.colors.primary),
        AppSpacing.xs.w,
        Text(
          title,
          style: context.textTheme.labelMedium
              ?.bold()
              .copyWith(letterSpacing: 0.8)
              .colour(context.colors.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _AvatarBox extends StatelessWidget {
  const _AvatarBox({this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    return QuickContainer(
      w: AppSizes.avatarLg,
      h: AppSizes.avatarLg,
      radius: AppRadius.md,
      clipBehavior: .hardEdge,
      borderColor: context.colors.primary.withValues(alpha: 0.4),
      borderWidth: 0.8,
      color: context.colors.surfaceContainer,
      child: imageUrl != null && imageUrl!.startsWith('http')
          ? AppImage.network(imageUrl: imageUrl!, fit: BoxFit.cover)
          : Icon(
              Icons.person_rounded,
              size: AppSizes.iconLg,
              color: context.colors.onSurfaceVariant,
            ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.info,
  });

  final String label;
  final String value;
  final Color? valueColor;

  /// Shown right after the label, e.g. an ⓘ button.
  final Widget? info;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  style: context.textTheme.bodySmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
              ),
              ?info,
            ],
          ),
        ),
        Text(
          value,
          style: context.textTheme.bodySmall?.semiBold().colour(
            valueColor ?? context.colors.onSurface,
          ),
        ),
      ],
    );
  }
}
