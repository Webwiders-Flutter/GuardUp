import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/booking.extension.dart';
import '/core/extensions/company.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/extensions/transaction.extension.dart';
import '/features/auth/data/enums/user_role.enum.dart';
import '/features/auth/data/models/user.model.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/enums/transaction_reference_type.enum.dart';
import '../../data/models/transaction.model.dart';

/// Route arguments for [PaymentSuccessScreen].
final class PaymentSuccessArgs {
  const PaymentSuccessArgs({
    required this.transaction,
    this.user,
    this.buttonText,
    this.nextRoute,
    this.nextExtra,
  });

  final TransactionModel transaction;

  /// Who paid; shown at the top of the receipt.
  final UserModel? user;

  /// Defaults to "Next" with a [nextRoute], else "OK".
  final String? buttonText;

  /// Opened by the button; without it the button closes this screen.
  final String? nextRoute;
  final Object? nextExtra;
}

/// Receipt shown after a payment. Back is disabled: only the button leaves it.
class PaymentSuccessScreen extends StatelessWidget {
  static const route = '/payment-success';

  const PaymentSuccessScreen({super.key, required this.args});

  final PaymentSuccessArgs args;

  @override
  Widget build(BuildContext context) {
    final transaction = args.transaction;
    final user = args.user;
    final nextRoute = args.nextRoute;
    // Static until a real payment gateway is connected.
    final gateway = transaction.gateway ?? context.l10n.stripeVerified;
    final subtitle = switch (transaction.referenceType) {
      TransactionReferenceType.booking =>
        context.l10n.bookingRequestSubmittedSubtitle,
      TransactionReferenceType.promotion =>
        context.l10n.adPaymentSuccessSubtitle,
      TransactionReferenceType.membership =>
        context.l10n.membershipPaymentSuccessSubtitle,
      TransactionReferenceType.registration =>
        context.l10n.registrationFeePaidSubtitle,
      TransactionReferenceType.other || null => null,
    };

    return PopScope(
      canPop: false,
      child: Scaffold(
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
                        AppSpacing.xl.h,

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

                              if (subtitle != null)
                                Text(
                                  subtitle,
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
                              if (user != null) ...[
                                _PayerHeader(user: user),
                                AppSpacing.lg.h,
                                Divider(
                                  height: 1,
                                  color: context.colors.outlineVariant,
                                ),
                                AppSpacing.lg.h,
                              ],

                              ..._paidForRows(context, transaction),

                              // 4c. Reference ID
                              _buildInfoRow(
                                context,
                                label: context.l10n.referenceId,
                                valueWidget: Text(
                                  transaction.referenceLabel,
                                  textAlign: TextAlign.end,
                                  style: context.textTheme.bodySmall?.bold(),
                                ),
                              ),
                              AppSpacing.md.h,

                              _buildInfoRow(
                                context,
                                label: context.l10n.receiptPaidOn,
                                valueWidget: Text(
                                  transaction.dateTime.readableDate,
                                  textAlign: TextAlign.end,
                                  style: context.textTheme.bodySmall?.medium(),
                                ),
                              ),
                              AppSpacing.md.h,
                              _buildInfoRow(
                                context,
                                label: context.l10n.paymentGateway,
                                valueWidget: Text(
                                  gateway,
                                  textAlign: TextAlign.end,
                                  style: context.textTheme.bodySmall?.medium(),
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
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          context.l10n.totalPaid.toUpperCase(),
                                          style: context.textTheme.titleSmall
                                              ?.bold(),
                                        ),
                                        AppSpacing.xs.h,
                                        Text(
                                          context
                                              .l10n
                                              .includesTaxesAndInsurance,
                                          style: context.textTheme.labelSmall
                                              ?.colour(
                                                context.colors.onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  AppSpacing.md.w,
                                  Text(
                                    transaction.amount.toUsd,
                                    textAlign: TextAlign.end,
                                    style: context.textTheme.headlineMedium
                                        ?.bold()
                                        .colour(context.colors.primary),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        AppSpacing.huge.h,

                        AppButton(
                          text:
                              args.buttonText ??
                              (nextRoute != null
                                  ? context.l10n.next
                                  : context.l10n.ok),
                          onPressed: () => nextRoute != null
                              ? context.go(nextRoute, extra: args.nextExtra)
                              : context.pop(),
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
      ),
    );
  }

  /// What was bought: a membership, the run of an ad, or the days and guards
  /// of a booking.
  List<Widget> _paidForRows(
    BuildContext context,
    TransactionModel transaction,
  ) {
    final l10n = context.l10n;
    final rows = <({String label, String value})>[];

    final promotion = transaction.promotion;
    if (promotion != null) {
      rows.addAll([
        (label: l10n.adTitle, value: promotion.title),
        (label: l10n.adStartDate, value: promotion.startDate.readableDate),
        (label: l10n.adEndDate, value: promotion.endDate.readableDate),
        (
          label: l10n.adDuration,
          value: l10n.adDurationDays(
            promotion.startDate.daysThrough(promotion.endDate),
          ),
        ),
      ]);
    }

    final membership = transaction.membership;
    if (membership != null) {
      final planName = membership.planSnapshot?.name;
      rows.addAll([
        if (planName != null && planName.isNotEmpty)
          (label: l10n.membershipPlan, value: planName),
        (label: l10n.validFrom, value: membership.startDate.readableDate),
        (label: l10n.validUntil, value: membership.endDate.readableDate),
      ]);
    }

    final booking = transaction.booking;
    if (booking != null) {
      final slots = [...?booking.slots]
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
      if (slots.isNotEmpty) {
        // One continuous stretch: the first start to the last end.
        final end = slots
            .map((slot) => slot.endsAt)
            .reduce((a, b) => a.isAfter(b) ? a : b);
        rows.add((
          label: l10n.receiptSchedule,
          value:
              '${slots.first.startsAt.formattedDateTime} –\n'
              '${end.formattedDateTime}',
        ));
      }
      final guards = booking.bodyguards?.map((g) => g.name).join(', ') ?? '';
      if (guards.isNotEmpty) {
        rows.add((label: l10n.receiptGuards, value: guards));
      }
      final address = booking.address?.trim() ?? '';
      if (address.isNotEmpty) {
        rows.add((label: l10n.receiptLocation, value: address));
      }
    }

    if (rows.isEmpty) return const [];
    return [
      for (final row in rows) ...[
        _buildInfoRow(
          context,
          label: row.label,
          valueWidget: Text(
            row.value,
            textAlign: TextAlign.end,
            style: context.textTheme.bodySmall?.medium(),
          ),
        ),
        AppSpacing.md.h,
      ],
      Divider(height: 1, color: context.colors.outlineVariant),
      AppSpacing.lg.h,
    ];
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

/// Name and initials of who paid.
class _PayerHeader extends StatelessWidget {
  const _PayerHeader({required this.user});

  final UserModel user;

  @override
  Widget build(BuildContext context) {
    final company = user.role == UserRole.company ? user.company : null;
    final name = company?.displayName ?? user.name;

    return Row(
      children: [
        QuickContainer(
          w: 16.wPercent(context),
          h: 16.wPercent(context),
          radius: AppRadius.full,
          color: context.colors.surfaceDim,
          border: Border.all(color: context.colors.primary, width: 1.5),
          alignment: Alignment.center,
          child: Text(
            name.getInitials(),
            style: context.textTheme.titleMedium?.bold().colour(
              context.colors.primary,
            ),
          ),
        ),
        AppSpacing.lg.w,
        Expanded(
          child: Text(name, style: context.textTheme.titleMedium?.bold()),
        ),
      ],
    );
  }
}
