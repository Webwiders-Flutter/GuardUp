import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/models/withdrawal_request.model.dart';

/// One withdrawal request: amount, status, the bank account it goes to, when it
/// was asked for and, when rejected, why.
class WithdrawalCard extends StatelessWidget {
  const WithdrawalCard({super.key, required this.request});

  final WithdrawalRequestModel request;

  String get _maskedAccountNumber {
    final number = request.accountNumber;
    return number.length > 4
        ? '•••• ${number.substring(number.length - 4)}'
        : number;
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = request.status.color(context);
    final reason = request.rejectionReason?.trim() ?? '';
    final processedAt = request.processedAt;

    return WrapperCard(
      padding: AppSpacing.lg.allPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              QuickContainer(
                w: 44,
                h: 44,
                radius: AppRadius.md,
                color: statusColor.withValues(alpha: 0.12),
                alignment: Alignment.center,
                child: Icon(
                  Icons.account_balance_rounded,
                  color: statusColor,
                  size: AppSizes.iconMd,
                ),
              ),
              AppSpacing.md.w,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      request.amount.toUsd,
                      style: context.textTheme.titleMedium?.bold(),
                    ),
                    AppSpacing.xxs.h,
                    Text(
                      request.createdAt.formattedDateTime,
                      style: context.textTheme.labelSmall?.colour(
                        context.colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              AppSpacing.sm.w,
              QuickContainer(
                radius: AppRadius.full,
                color: statusColor.withValues(alpha: 0.12),
                px: AppSpacing.sm,
                py: 2.0,
                child: Text(
                  request.status.label,
                  style: context.textTheme.labelSmall?.semiBold().colour(
                    statusColor,
                  ),
                ),
              ),
            ],
          ),
          AppSpacing.md.h,
          Text(
            '${request.bankName} • $_maskedAccountNumber',
            style: context.textTheme.bodyMedium?.semiBold(),
          ),
          AppSpacing.xxs.h,
          Text(
            request.accountHolder,
            style: context.textTheme.bodySmall?.colour(
              context.colors.onSurfaceVariant,
            ),
          ),
          AppSpacing.xs.h,
          Text(
            context.l10n.withdrawalRequestNumber(request.requestNumber),
            style: context.textTheme.labelSmall?.colour(
              context.colors.onSurfaceVariant,
            ),
          ),
          if (processedAt != null) ...[
            AppSpacing.xxs.h,
            Text(
              context.l10n.withdrawalProcessedOn(processedAt.formattedDateTime),
              style: context.textTheme.labelSmall?.colour(
                context.colors.onSurfaceVariant,
              ),
            ),
          ],
          if (reason.isNotEmpty) ...[
            AppSpacing.md.h,
            QuickContainer(
              p: AppSpacing.md,
              radius: AppRadius.md,
              color: context.colors.error.withValues(alpha: 0.08),
              child: Text(
                context.l10n.withdrawalRejectionReason(reason),
                style: context.textTheme.bodySmall?.colour(
                  context.colors.error,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
