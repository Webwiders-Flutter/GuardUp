import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '../../../../core/extensions/number.extension.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/state/api_state.dart';
import '/features/booking/booking.dart';
import '/features/settings/settings.dart';
import '/features/auth/bloc/auth_bloc.dart';
import '/features/auth/data/enums/user_role.enum.dart';
import '/features/auth/data/models/user.model.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/models/transaction.model.dart';
import '/features/auth/presentation/screens/admin_approval.screen.dart';
import '/core/extensions/company.extension.dart';

/// Route arguments for [PaymentSuccessScreen]. The action button opens
/// [nextRoute] with [nextExtra]: replacing the stack (`go`) by default, or on
/// top of it when [pushNext] is true. With [popOnNext] it only closes this
/// screen, for the caller that pushed it to carry on.
final class PaymentSuccessArgs {
  const PaymentSuccessArgs({
    this.transaction,
    this.user,
    this.buttonText,
    this.nextRoute,
    this.nextExtra,
    this.pushNext = false,
    this.bookingRequest,
    this.subtitle,
    this.popOnNext = false,
  });

  final TransactionModel? transaction;
  final UserModel? user;
  final String? buttonText;
  final String? nextRoute;
  final Object? nextExtra;
  final bool pushNext;
  final CreateBookingRequest? bookingRequest;

  /// What was paid for; defaults to the booking confirmation line.
  final String? subtitle;
  final bool popOnNext;
}

/// Screen displaying a luxury payment confirmation receipt matching GuardUp design standards.
class PaymentSuccessScreen extends StatelessWidget {
  static const route = '/payment-success';

  final TransactionModel? transaction;
  final UserModel? user;
  final String? buttonText;

  /// Route opened by the action button; defaults to [AdminApprovalScreen.route].
  final String? nextRoute;
  final Object? nextExtra;
  final bool pushNext;
  final CreateBookingRequest? bookingRequest;
  final String? subtitle;
  final bool popOnNext;

  const PaymentSuccessScreen({
    super.key,
    this.transaction,
    this.user,
    this.buttonText,
    this.nextRoute,
    this.nextExtra,
    this.pushNext = false,
    this.bookingRequest,
    this.subtitle,
    this.popOnNext = false,
  });

  PaymentSuccessScreen.fromArgs(PaymentSuccessArgs? args, {super.key})
    : transaction = args?.transaction,
      user = args?.user,
      buttonText = args?.buttonText,
      nextRoute = args?.nextRoute,
      nextExtra = args?.nextExtra,
      pushNext = args?.pushNext ?? false,
      bookingRequest = args?.bookingRequest,
      subtitle = args?.subtitle,
      popOnNext = args?.popOnNext ?? false;

  @override
  Widget build(BuildContext context) {
    final authState = context.read<AuthBloc>().state;
    final effectiveUser = user ?? authState.user;
    final isGuard =
        (effectiveUser?.role == UserRole.guard) || authState.isGuard;
    final companyName = (effectiveUser?.name.isNotEmpty == true
        ? effectiveUser!.name
        : (authState.user?.company?.displayName ?? 'SecurePro Security Ltd.'));
    final officerName = (effectiveUser?.name.isNotEmpty == true
        ? effectiveUser!.name
        : (authState.user?.name.isNotEmpty == true
              ? authState.user!.name
              : 'Michael Carter'));
    final initials = companyName.isNotEmpty ? companyName.getInitials() : 'SP';
    final referenceId =
        transaction?.referenceId ??
        transaction?.bookingId ??
        (authState.user?.metadata?['payment_reference'] as String?) ??
        '#GD-884920';
    final scheduleText =
        transaction?.scheduleText ??
        transaction?.formattedDate ??
        'Today, 2:00 PM – 4:00 PM';
    final dynamicFee =
        transaction?.amount ??
        double.tryParse(
          authState.user?.metadata?['payment_amount']?.toString() ?? '',
        ) ??
        context.read<AdminSettingsCubit>().getRegistrationFee(
          isGuard ? UserRole.guard : UserRole.company,
        );
    final amountText = dynamicFee.toUsd;
    final gateway = transaction?.gateway ?? context.l10n.stripeVerified;
    final discountNote =
        transaction?.discountNote ?? context.l10n.incMembershipDiscount;
    final effectiveButtonText = buttonText ?? context.l10n.next;

    return Scaffold(
      backgroundColor: context.colors.transparent,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: context.horizontalEdgeInsets,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      AppSpacing.colossal.h,

                      // 1. Verified Shield Badge (Gold outline, no glow around icon)
                      Center(
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            QuickContainer(
                              w: 114,
                              h: 114,
                              radius: AppRadius.round,
                              color: context.colors.surfaceDim,
                              border: Border.all(
                                color: context.colors.primary.withValues(
                                  alpha: 0.85,
                                ),
                                width: 1.5,
                              ),
                              alignment: Alignment.center,
                              child: Assets.svg.verifiedShieldBadge.svg(
                                width: AppSizes.iconGiant,
                                height: AppSizes.iconGiant,
                              ),
                            ),
                            Positioned(
                              bottom: -2,
                              right: -2,
                              child: Container(
                                width: AppSizes.iconMdl,
                                height: AppSizes.iconMdl,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: context.colors.success,
                                  border: Border.all(
                                    color: context.colors.surfaceDim,
                                    width: 3,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.check,
                                  size: AppSizes.iconSm,
                                  color: context.colors.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppSpacing.xl.h,

                      // 2. Heading: "Payment Successful!"
                      QuickContainer(
                        shadows: [
                          // Upward subtle success glow radiating above the card
                          BoxShadow(
                            color: context.colors.success.withValues(
                              alpha: 0.30,
                            ),
                            blurRadius: 120,
                            spreadRadius: 8,
                            offset: Offset(0, 10),
                          ),
                        ],
                        child: Column(
                          mainAxisSize: .min,
                          children: [
                            Text(
                              context.l10n.paymentSuccessTitle,
                              textAlign: TextAlign.center,
                              style: context.textTheme.headlineLarge
                                  ?.semiBold(),
                            ),
                            AppSpacing.xs.h,

                            // 3. Subtitle: "Your Booking has been confirmed."
                            Text(
                              subtitle ?? context.l10n.bookingConfirmedSubtitle,
                              textAlign: TextAlign.center,
                              style: context.textTheme.bodyMedium?.colour(
                                context.colors.onSurfaceVariant,
                              ),
                            ),
                            AppSpacing.xl.h,
                          ],
                        ),
                      ),

                      // 4. Receipt Details Card via WrapperCard (Upward success glow + visible dividers)
                      WrapperCard(
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.xxl,
                          vertical: AppSpacing.xxxl,
                        ),
                        borderWidth: 1.2,

                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 4a. Header Row (Guard vs Company)
                            if (isGuard)
                              Row(
                                children: [
                                  QuickContainer(
                                    w: 14.wPercent(context),
                                    h: 14.wPercent(context),
                                    radius: AppRadius.full,
                                    color: context.colors.surfaceDim,
                                    border: Border.all(
                                      color: context.colors.primary,
                                      width: 1.5,
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      Icons.person_rounded,
                                      color: context.colors.primary,
                                      size: AppSizes.iconMd,
                                    ),
                                  ),
                                  AppSpacing.md.w,
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          context.l10n.assignedOfficer,
                                          style: context.textTheme.labelSmall
                                              ?.semiBold()
                                              .copyWith(
                                                color: context
                                                    .colors
                                                    .onSurfaceVariant,
                                                letterSpacing: 0.8,
                                              ),
                                        ),
                                        AppSpacing.xxs.h,
                                        Text(
                                          officerName,
                                          style: context.textTheme.titleSmall
                                              ?.bold(),
                                        ),
                                      ],
                                    ),
                                  ),
                                  QuickContainer(
                                    px: AppSpacing.sm,
                                    py: AppSpacing.xxs,
                                    radius: AppRadius.round,
                                    color: context.colors.success.withValues(
                                      alpha: 0.15,
                                    ),
                                    border: Border.all(
                                      color: context.colors.success.withValues(
                                        alpha: 0.5,
                                      ),
                                      width: 1,
                                    ),
                                    child: Text(
                                      context.l10n.armedEscort,
                                      style: context.textTheme.labelSmall
                                          ?.semiBold()
                                          .copyWith(
                                            color: context.colors.success,
                                          ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              Row(
                                children: [
                                  QuickContainer(
                                    w: 16.wPercent(context),
                                    h: 16.wPercent(context),
                                    radius: AppRadius.full,
                                    color: context.colors.surfaceDim,
                                    border: Border.all(
                                      color: context.colors.primary,
                                      width: 1.5,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      initials,
                                      style: context.textTheme.titleMedium
                                          ?.bold()
                                          .colour(context.colors.primary),
                                    ),
                                  ),
                                  AppSpacing.lg.w,
                                  Expanded(
                                    child: Text(
                                      companyName,
                                      style: context.textTheme.titleMedium
                                          ?.bold(),
                                    ),
                                  ),
                                ],
                              ),
                            AppSpacing.lg.h,

                            // 4b. Divider below company header (visible hairline)
                            Divider(
                              height: 1,
                              color: context.colors.outlineVariant,
                            ),
                            AppSpacing.lg.h,

                            // 4c. Reference ID
                            _buildInfoRow(
                              context,
                              label: context.l10n.referenceId,
                              valueWidget: Text(
                                referenceId,
                                style: context.textTheme.bodySmall?.medium(),
                              ),
                            ),
                            AppSpacing.md.h,

                            // 4d. Date & Schedule
                            _buildInfoRow(
                              context,
                              label: context.l10n.dateAndSchedule,
                              valueWidget: Text(
                                scheduleText,
                                style: context.textTheme.bodySmall?.medium(),
                              ),
                            ),
                            AppSpacing.md.h,

                            // 4e. Payment Gateway (Stripe Verified)
                            _buildInfoRow(
                              context,
                              label: context.l10n.paymentGateway,
                              valueWidget: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      gateway,
                                      style: context.textTheme.bodySmall
                                          ?.medium(),
                                    ),
                                  ),
                                  AppSpacing.sm.w,
                                  Assets.svg.paymentVerified.svg(
                                    height: AppSizes.iconXs,
                                  ),
                                ],
                              ),
                            ),
                            AppSpacing.lg.h,

                            // 4f. Divider above Total Paid (visible hairline)
                            Divider(
                              height: 1,
                              color: context.colors.outlineVariant,
                            ),
                            AppSpacing.lg.h,

                            // 4g. Total Paid Row
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(
                                  context.l10n.totalPaid,
                                  style: context.textTheme.titleMedium
                                      ?.medium(),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      amountText,
                                      style: context.textTheme.headlineMedium
                                          ?.bold()
                                          .colour(context.colors.primary),
                                    ),
                                    if (discountNote.isNotEmpty) ...[
                                      AppSpacing.xs.h,
                                      Text(
                                        discountNote,
                                        style: context.textTheme.bodySmall
                                            ?.colour(
                                              context.colors.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      AppSpacing.huge.h,

                      // 5. Action Button (default "Next ->")
                      if (bookingRequest != null)
                        BlocProvider(
                          create: (_) => sl<BookingActionCubit>(),
                          child:
                              BlocConsumer<
                                BookingActionCubit,
                                ApiState<BookingModel>
                              >(
                                listener: (context, state) {
                                  if (state.isSuccess &&
                                      state.dataOrNull != null) {
                                    final booking = state.dataOrNull!;
                                    final target =
                                        nextRoute ??
                                        BookingConfirmedScreen.route;
                                    final extra =
                                        nextExtra is BookingConfirmedArgs
                                        ? (nextExtra as BookingConfirmedArgs)
                                              .copyWith(
                                                bookingId:
                                                    booking.bookingNumber,
                                              )
                                        : nextExtra;
                                    if (pushNext) {
                                      context.push(target, extra: extra);
                                    } else {
                                      context.go(target, extra: extra);
                                    }
                                  } else if (state.isFailure) {
                                    AppSnackbar.error(
                                      context.apiErrorText(
                                        state.errorOrNull,
                                        fallback: state.errorMessageOrNull,
                                      ),
                                    );
                                  }
                                },
                                builder: (context, state) {
                                  return AppButton(
                                    text: effectiveButtonText,
                                    isLoading: state.isLoading,
                                    onPressed: () => context
                                        .read<BookingActionCubit>()
                                        .createBooking(bookingRequest!),
                                  );
                                },
                              ),
                        )
                      else
                        AppButton(
                          text: effectiveButtonText,
                          onPressed: () {
                            if (popOnNext) {
                              context.pop();
                              return;
                            }
                            final target =
                                nextRoute ?? AdminApprovalScreen.route;
                            if (pushNext) {
                              context.push(target, extra: nextExtra);
                            } else {
                              context.go(target, extra: nextExtra);
                            }
                          },
                        ),
                      AppSpacing.huge.h,
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context, {
    required String label,
    required Widget valueWidget,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: context.textTheme.bodySmall?.colour(
            context.colors.onSurfaceVariant,
          ),
        ),
        AppSpacing.md.w,
        Flexible(child: valueWidget),
      ],
    );
  }
}
