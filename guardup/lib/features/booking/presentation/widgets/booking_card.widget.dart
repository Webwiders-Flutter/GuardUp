import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/company/company.dart';
import '/features/rating_and_reviews/rating_and_reviews.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/enums/booking_status.enum.dart';
import '../../data/models/booking.model.dart';
import '/core/extensions/localization.extension.dart';

/// A sleek, luxury card widget presenting a bodyguard booking assignment.
///
/// Features dynamic UI adaptations according to role perspective:
/// - **Customer Role ([UserRole.customer])**:
///   - Highlights the assigned operative (bodyguard avatar with verified badge,
///     name, specialization tag, star rating, review count, and years of experience).
///   - Completed state with review displays an embedded review & star rating box
///     plus a prominent [Book Again] action.
///   - Completed state without review displays [Rate & Review →] and [Book Again].
///   - Running state displays live start & ETA info plus [Track Live Location →] and [Chat].
///
/// - **Guard / Operative Role ([UserRole.guard])**:
///   - Highlights the client details (customer avatar, customer name, schedule,
///     pickup address, booking reference ID).
///   - Pending: [Accept Request] & [Reject].
///   - Running: [Chat] & [Share Location].
///   - Completed: Clean view without action buttons.
class BookingCard extends StatelessWidget {
  /// The booking domain model holding operative, customer, and schedule details.
  final BookingModel booking;

  /// The perspective role governing card layout. Defaults to customer if [isCustomerView] is true,
  /// otherwise resolves from auth session or defaults to [UserRole.guard].
  final UserRole? role;

  /// Explicit flag to force customer view.
  final bool? isCustomerView;

  /// Optional card tap callback.
  final VoidCallback? onTap;

  // ── Guard Callbacks ────────────────────────────────────────────────────────
  final VoidCallback? onAccept;
  final VoidCallback? onReject;
  final VoidCallback? onViewDetails;

  // ── Customer Callbacks ─────────────────────────────────────────────────────
  final VoidCallback? onRateAndReview;
  final VoidCallback? onBookAgain;
  final VoidCallback? onTrackLocation;
  final VoidCallback? onCancelRequest;

  // ── Shared Callbacks ───────────────────────────────────────────────────────
  final VoidCallback? onChat;
  final Widget? customBottomAction;

  /// Whether to suppress all bottom action buttons (defaults to false).
  final bool noAction;

  const BookingCard({
    super.key,
    required this.booking,
    this.role,
    this.isCustomerView,
    this.noAction = false,
    this.onTap,
    this.onAccept,
    this.onReject,
    this.onViewDetails,
    this.onRateAndReview,
    this.onBookAgain,
    this.onTrackLocation,
    this.onCancelRequest,
    this.onChat,
    this.customBottomAction,
  });

  bool get _isCustomer {
    if (isCustomerView != null) return isCustomerView!;
    return role == UserRole.customer;
  }

  bool get _hasBottomActions {
    if (noAction) return false;
    if (customBottomAction != null) return true;
    if (_isCustomer) {
      return booking.status != BookingStatus.paymentPending &&
          booking.status != BookingStatus.rejected &&
          booking.status != BookingStatus.cancelled &&
          booking.status != BookingStatus.expired;
    }
    // Guard has actions on Pending and Running
    switch (booking.status) {
      case BookingStatus.pending:
      case BookingStatus.confirmed:
        return true;
      case BookingStatus.paymentPending:
      case BookingStatus.completed:
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
      case BookingStatus.expired:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return WrapperCard(
      onTap: onTap,
      padding: AppSpacing.lg.allPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // -------------------------------------------------------------------
          // 1. Top Section (Avatar, Status Pill, Name, Credentials, Rate)
          // -------------------------------------------------------------------
          _isCustomer
              ? _buildCustomerViewHeader(context)
              : _buildGuardViewHeader(context),
          AppSpacing.xs.h,
          Divider(color: context.colors.outline, thickness: 0.2),
          AppSpacing.ssm.h,

          // -------------------------------------------------------------------
          // 2. Middle Section (Schedule, Tracking / Location, Reference #)
          // -------------------------------------------------------------------
          _isCustomer
              ? _buildCustomerViewMiddle(context)
              : _buildGuardViewMiddle(context),

          // -------------------------------------------------------------------
          // 4. Dynamic Bottom Action Buttons
          // -------------------------------------------------------------------
          if (_hasBottomActions) ...[
            AppSpacing.smd.h,
            Divider(color: context.colors.outline, thickness: 0.2),
            AppSpacing.smd.h,
            _buildActionButtons(context),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // CUSTOMER VIEW BUILDERS
  // ===========================================================================

  BodyGuardModel get _primaryGuard =>
      booking.bodyguards?.firstOrNull ?? const BodyGuardModel(id: '');

  String _scheduleText(BuildContext context) {
    final slots = booking.slots;
    if (slots == null || slots.isEmpty) return booking.createdAt.readableDate;
    final sorted = List.of(slots)
      ..sort((a, b) {
        final dateCmp = a.startDate.compareTo(b.startDate);
        if (dateCmp != 0) return dateCmp;
        final aMinutes = a.startTime.hour * 60 + a.startTime.minute;
        final bMinutes = b.startTime.hour * 60 + b.startTime.minute;
        return aMinutes.compareTo(bMinutes);
      });
    final first = sorted.first;
    return '${first.startDate.readableDate} • ${first.startTime.format(context)}';
  }

  Widget _buildCustomerViewHeader(BuildContext context) {
    final company = booking.company;
    final guard = _primaryGuard;
    final avatarUrl = company != null ? company.logoUrl : guard.profileImageUrl;
    final isNetworkAvatar = avatarUrl != null && avatarUrl.startsWith('http');
    final isVerified = company != null
        ? company.accountStatus == UserStatus.active
        : guard.isVerified;
    final displayName = company != null ? company.displayName : guard.name;
    final subtitle = company != null
        ? (company.bio?.trim().isNotEmpty == true
              ? company.bio!.trim()
              : (company.address?.trim().isNotEmpty == true
                    ? company.address!.trim()
                    : null))
        : _primaryGuard.specializationLine;
    final rating = company != null ? company.rating : guard.rating;
    final reviewCount = company != null
        ? company.reviewCount
        : guard.reviewCount;
    final experienceYears = company != null
        ? (company.experienceYears ?? 0)
        : guard.experienceYears;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Avatar with Verified Badge (Squircle matching the design)
        Stack(
          clipBehavior: Clip.none,
          children: [
            isNetworkAvatar
                ? AppImage.network(
                    imageUrl: avatarUrl,
                    width: 20.wPercent(context),
                    height: 11.hPercent(context),
                    fit: BoxFit.cover,
                    borderRadius: AppRadius.sm.toBorderRadius,
                  )
                : company != null
                ? QuickContainer(
                    w: 20.wPercent(context),
                    h: 11.hPercent(context),
                    radius: AppRadius.sm,
                    color: context.colors.surfaceDim,
                    border: Border.all(
                      color: context.colors.primary,
                      width: 1.2,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      company.initials ?? company.displayName.getInitials(),
                      style: context.textTheme.titleMedium?.bold().colour(
                        context.colors.primary,
                      ),
                    ),
                  )
                : AppImage.asset(
                    assetPath: avatarUrl ?? Assets.images.profilePicture.path,
                    width: 20.wPercent(context),
                    height: 11.hPercent(context),
                    fit: BoxFit.cover,
                    borderRadius: AppRadius.sm.toBorderRadius,
                  ),
            if (isVerified)
              Positioned(
                right: -2,
                bottom: -2,
                child: QuickContainer(
                  shape: QuickContainerShape.circle,
                  color: context.colors.surface,
                  p: 2,
                  child: QuickContainer(
                    shape: QuickContainerShape.circle,
                    color: context.colors.primary,
                    p: 2,
                    child: Icon(
                      Icons.check_rounded,
                      size: AppSizes.iconTiny,
                      color: context.colors.onPrimary,
                    ),
                  ),
                ),
              ),
          ],
        ),
        AppSpacing.md.w,

        // Status Badge, Name, Specialization/Bio, Star Rating Row
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildStatusBadge(context),
              AppSpacing.xs.h,
              Text(
                displayName,
                style: context.textTheme.titleMedium?.bold(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null) ...[
                AppSpacing.xxs.h,
                Text(
                  subtitle,
                  style: context.textTheme.bodySmall?.colour(
                    context.colors.primary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              AppSpacing.xs.h,
              Row(
                children: [
                  RatingStars(rating: rating, size: AppSizes.iconXs),
                  Text(
                    '  •  ',
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    '$reviewCount reviews',
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    '  •  ',
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '$experienceYears yrs exp',
                      style: context.textTheme.labelSmall?.colour(
                        context.colors.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        AppSpacing.xs.w,

        // Hourly Rate (e.g. "$60.00 /hr")
        _buildBookingAmount(context),
      ],
    );
  }

  Widget _buildCustomerViewMiddle(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoRow(
          context: context,
          icon: Icon(
            Icons.calendar_today_outlined,
            size: AppSizes.iconSm,
            color: context.colors.primary,
          ),
          text: _scheduleText(context),
        ),
        AppSpacing.sm.h,
        _buildInfoRow(
          context: context,
          icon: Assets.svg.location.svg(
            width: AppSizes.iconSm,
            height: AppSizes.iconSm,
            colorFilter: ColorFilter.mode(
              context.colors.primary,
              BlendMode.srcIn,
            ),
          ),
          text: booking.address?.trim().isNotEmpty == true
              ? booking.address!
              : (booking.company?.address?.trim().isNotEmpty == true
                    ? booking.company!.address!
                    : context.l10n.notSpecified),
        ),
      ],
    );
  }

  // ===========================================================================
  // GUARD VIEW BUILDERS
  // ===========================================================================

  Widget _buildGuardViewHeader(BuildContext context) {
    final avatarUrl = booking.customer?.profileImageUrl;
    final isNetworkAvatar = avatarUrl != null && avatarUrl.startsWith('http');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Circular Customer Avatar
        isNetworkAvatar
            ? AppImage.network(
                imageUrl: avatarUrl,
                width: 16.wPercent(context),
                height: 16.wPercent(context),
                shape: BoxShape.circle,
                fit: BoxFit.cover,
              )
            : AppImage.asset(
                assetPath: avatarUrl ?? Assets.images.profilePicture.path,
                width: 16.wPercent(context),
                height: 16.wPercent(context),
                shape: BoxShape.circle,
                fit: BoxFit.cover,
              ),
        AppSpacing.md.w,

        // Status Badge + Customer Name Column
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: .spaceBetween,
                children: [
                  _buildStatusBadge(context),
                  _buildBookingAmount(context),
                ],
              ),
              AppSpacing.xs.h,
              Text(
                booking.customer?.name ?? context.l10n.clientAccount,
                style: context.textTheme.titleMedium?.bold(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),

        // Hourly Rate (e.g. "$60 /hr")
      ],
    );
  }

  Widget _buildGuardViewMiddle(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoRow(
          context: context,
          icon: Icon(
            Icons.calendar_today_outlined,
            size: AppSizes.iconSm,
            color: context.colors.primary,
          ),
          text: _scheduleText(context),
        ),
        AppSpacing.sm.h,
        _buildInfoRow(
          context: context,
          icon: Assets.svg.location.svg(
            width: AppSizes.iconXs,
            height: AppSizes.iconXs,
            colorFilter: ColorFilter.mode(
              context.colors.primary,
              BlendMode.srcIn,
            ),
          ),
          text: booking.address?.trim().isNotEmpty == true
              ? booking.address!
              : (booking.company?.address?.trim().isNotEmpty == true
                    ? booking.company!.address!
                    : context.l10n.notSpecified),
        ),
        AppSpacing.sm.h,
        _buildInfoRow(
          context: context,
          icon: Assets.svg.docPage.svg(
            width: AppSizes.iconXs,
            height: AppSizes.iconXs,
            colorFilter: ColorFilter.mode(
              context.colors.primary,
              BlendMode.srcIn,
            ),
          ),
          text: booking.bookingNumber,
        ),
      ],
    );
  }

  // ===========================================================================
  // COMMON SHARED SUBCOMPONENTS
  // ===========================================================================

  Widget _buildBookingAmount(BuildContext context) {
    final amount = role == UserRole.customer
        ? booking.totalAmount
        : (booking.totalAmount -
                  booking.taxAmount +
                  booking.discountAmount -
                  booking.platformCommissionAmount)
              .clamp(0.0, double.infinity);

    return Text(
      amount.toUsd,
      style: context.textTheme.titleMedium?.bold().colour(
        context.colors.primary,
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context) {
    final status = booking.status;
    final color = status.badgeColor(context);
    final bgColor = status.badgeBackgroundColor(context);
    final borderColor = status.badgeBorderColor(context);

    return QuickContainer(
      radius: AppRadius.sm,
      color: bgColor,
      border: Border.all(color: borderColor, width: 1.0),
      px: AppSpacing.sm,
      py: 3.0,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status.hasDot) ...[
            QuickContainer(
              shape: QuickContainerShape.circle,
              color: color,
              w: 6,
              h: 6,
            ),
            AppSpacing.xs.w,
          ],
          Text(
            status.label,
            style: context.textTheme.labelSmall?.semiBold().colour(color),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow({
    required BuildContext context,
    required Widget icon,
    required String text,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        icon,
        AppSpacing.sm.w,
        Expanded(
          child: Text(
            text,
            style: context.textTheme.bodySmall?.colour(
              context.colors.onSurfaceVariant,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // DYNAMIC ACTION BUTTONS
  // ===========================================================================

  Widget _buildActionButtons(BuildContext context) {
    if (customBottomAction != null) {
      return customBottomAction!;
    }

    if (_isCustomer) {
      return _buildCustomerActions(context);
    }
    return _buildGuardActions(context);
  }

  /// Customer perspective action buttons
  Widget _buildCustomerActions(BuildContext context) {
    switch (booking.status) {
      // 1. Confirmed State -> [Rate & Review] & [Book Again] when completed,
      //    otherwise [Track Live Location →] & [Chat]
      case BookingStatus.completed:
        return _buildCompletedCustomerActions(context);
      case BookingStatus.confirmed:
        if (booking.isCompleted) {
          return _buildCompletedCustomerActions(context);
        }
        return Row(
          children: [
            Expanded(
              flex: 3,
              child: AppButton(
                text: context.l10n.trackLiveLocation,
                trailing: Icon(
                  Icons.arrow_forward_rounded,
                  size: AppSizes.iconSm,
                  color: context.colors.onPrimary,
                ),
                type: ButtonType.primary,
                size: ButtonSize.normal,
                onPressed: onTrackLocation,
              ),
            ),
            AppSpacing.md.w,
            Expanded(
              flex: 1,
              child: AppButton(
                text: context.l10n.navChat,
                type: ButtonType.secondaryOff,
                backgroundColor: context.colors.surfaceContainerHigh,
                foregroundColor: context.colors.onSurface,
                border: BorderSide(
                  color: context.colors.outlineVariant.withValues(alpha: 0.6),
                ),
                size: ButtonSize.normal,
                onPressed: onChat,
              ),
            ),
          ],
        );

      // 3. Pending State -> [Cancel Request]
      case BookingStatus.pending:
        return AppButton(
          text: context.l10n.cancelRequest,
          type: ButtonType.secondaryOff,
          backgroundColor: context.colors.surfaceContainerHigh,
          foregroundColor: context.colors.onSurface,
          border: BorderSide(
            color: context.colors.outlineVariant.withValues(alpha: 0.6),
          ),
          size: ButtonSize.normal,
          onPressed: onCancelRequest,
        );

      case BookingStatus.paymentPending:
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
      case BookingStatus.expired:
        return const SizedBox.shrink();
    }
  }

  Widget _buildCompletedCustomerActions(BuildContext context) {
    // Rate & Review only until the booking has been reviewed.
    final isReviewed = booking.review != null;

    return Row(
      children: [
        if (!isReviewed) ...[
          Expanded(
            flex: 3,
            child: AppButton(
              text: context.l10n.rateReview,
              trailing: Icon(
                Icons.arrow_forward_rounded,
                size: AppSizes.iconSm,
                color: context.colors.onPrimary,
              ),
              type: ButtonType.primary,
              size: ButtonSize.normal,
              onPressed: onRateAndReview,
            ),
          ),
          AppSpacing.md.w,
        ],
        Expanded(
          flex: 2,
          child: AppButton(
            text: context.l10n.bookAgain,
            type: ButtonType.secondaryOff,
            backgroundColor: context.colors.surfaceContainerHigh,
            foregroundColor: context.colors.onSurface,
            border: BorderSide(
              color: context.colors.outlineVariant.withValues(alpha: 0.6),
            ),
            size: ButtonSize.normal,
            onPressed: onBookAgain,
          ),
        ),
      ],
    );
  }

  /// Guard perspective action buttons
  Widget _buildGuardActions(BuildContext context) {
    switch (booking.status) {
      // 1. Pending Confirmation State -> [Accept Request] & [Reject]
      case BookingStatus.pending:
        return Row(
          children: [
            Expanded(
              flex: 2,
              child: AppButton(
                text: context.l10n.acceptRequest,
                type: ButtonType.primary,
                size: ButtonSize.normal,
                onPressed: onAccept,
              ),
            ),
            AppSpacing.md.w,
            Expanded(
              flex: 1,
              child: AppButton(
                text: context.l10n.reject,
                type: ButtonType.secondaryOff,
                backgroundColor: context.colors.surfaceContainerHigh,
                foregroundColor: context.colors.onSurface,
                border: BorderSide(
                  color: context.colors.outlineVariant.withValues(alpha: 0.6),
                ),
                size: ButtonSize.normal,
                onPressed: onReject,
              ),
            ),
          ],
        );

      // 2. Confirmed State -> [Chat] & [View Details]
      case BookingStatus.confirmed:
        return Row(
          children: [
            Expanded(
              child: AppButton(
                text: context.l10n.navChat,
                type: ButtonType.primary,
                size: ButtonSize.normal,
                onPressed: onChat,
              ),
            ),
            AppSpacing.md.w,
            Expanded(
              child: AppButton(
                text: context.l10n.viewDetails,
                type: ButtonType.secondaryOff,
                backgroundColor: context.colors.surfaceContainerHigh,
                foregroundColor: context.colors.onSurface,
                border: BorderSide(
                  color: context.colors.outlineVariant.withValues(alpha: 0.6),
                ),
                size: ButtonSize.normal,
                onPressed: onViewDetails,
              ),
            ),
          ],
        );

      // 3. Cancelled / Completed / PaymentPending State -> No action buttons
      case BookingStatus.paymentPending:
      case BookingStatus.completed:
      case BookingStatus.rejected:
      case BookingStatus.cancelled:
      case BookingStatus.expired:
        return const SizedBox.shrink();
    }
  }
}
