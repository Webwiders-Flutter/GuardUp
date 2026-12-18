import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/promotion.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/string.extension.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/features/transactions/data/enums/transaction_reference_type.enum.dart';
import '/features/transactions/data/models/transaction_filters.model.dart';
import '/features/transactions/presentation/screens/transactions_management.screen.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/app_detail_page.dart';
import '/shared/widgets/sections/app_detail_section.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../data/enums/promotion_phase.enum.dart';
import '../../data/models/promotion.model.dart';
import '../../di/promotion.providers.dart';
import '../widgets/ad_summary_card.widget.dart';

/// Side panel with one ad: its banner, schedule, fee and company. The admin
/// can suspend or restore it and open the company.
class PromotionDetailsScreen extends ConsumerWidget {
  const PromotionDetailsScreen({super.key, required this.promotionId});

  final String promotionId;

  /// Completes when the panel is closed.
  static Future<void> show({
    required BuildContext context,
    required String promotionId,
  }) {
    return AppSidePanel.showDetails(
      context: context,
      title: 'Advertisement Details',
      body: PromotionDetailsScreen(promotionId: promotionId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPromotion = ref.watch(promotionDetailsProvider(promotionId));

    return asyncPromotion.when(
      skipLoadingOnReload: true,
      loading: () => const AppStateView(type: AppViewType.loading),
      error: (_, _) => AppStateView(
        type: AppViewType.error,
        message: 'Failed to load advertisement details',
        subtitle: asyncPromotion.errorMessage,
        actionText: 'Retry',
        onAction: () => ref.invalidate(promotionDetailsProvider(promotionId)),
      ),
      data: (promotion) => _PromotionBody(promotion: promotion),
    );
  }
}

/// The ad, with suspend / restore pinned to the bottom.
class _PromotionBody extends ConsumerWidget {
  const _PromotionBody({required this.promotion});

  final PromotionModel promotion;

  Future<void> _suspend(BuildContext context, WidgetRef ref) async {
    final result = await AppPopup.showRejectWithReason(
      context,
      title: 'Suspend advertisement',
      message:
          'Customers will stop seeing "${promotion.title}" and the company '
          'cannot edit or switch it. The company is notified with the reason.',
      confirmLabel: 'Suspend',
      hintText: 'Explain why this advertisement is being suspended',
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm || reason == null) return;
    if (!context.mounted) return;

    final provider = promotionStatusControllerProvider(promotion.id);
    final saved = await ref.read(provider.notifier).suspend(reason);
    if (context.mounted) _report(ref, saved, 'Advertisement suspended');
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final result = await AppPopup.show(
      context: context,
      title: 'Restore advertisement',
      message:
          '"${promotion.title}" will be switched on again and the company is '
          'notified. Its dates do not change.',
      icon: Icons.lock_open_rounded,
    );
    if (result?.action != PopupAction.confirm || !context.mounted) return;

    final provider = promotionStatusControllerProvider(promotion.id);
    final saved = await ref.read(provider.notifier).restore();
    if (context.mounted) _report(ref, saved, 'Advertisement restored');
  }

  void _report(WidgetRef ref, bool saved, String successMessage) {
    final provider = promotionStatusControllerProvider(promotion.id);
    AppSnackbar.show(
      message: saved ? successMessage : ref.read(provider).errorMessage,
      type: saved ? SnackbarType.success : SnackbarType.error,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSaving = ref
        .watch(promotionStatusControllerProvider(promotion.id))
        .isLoading;
    final phase = promotion.phaseOn(DateTime.now());
    final isBlocked = promotion.status.isBlocked;
    final canUpdate = ref.can(
      PermissionResource.promotions,
      PermissionAction.update,
    );
    final canViewTransactions = ref.can(
      PermissionResource.transactions,
      PermissionAction.read,
    );

    return AppDetailPage(
      actions: [
        if (canViewTransactions)
          AppButton.outline(
            text: 'See Transactions',
            size: .small,
            fullWidth: false,
            icon: Icons.receipt_long_outlined,
            onPressed: () {
              Navigator.of(
                context,
                rootNavigator: true,
              ).popUntil((route) => route is! PopupRoute);
              context.go(
                TransactionsManagementScreen.route,
                extra: TransactionScopeFilter(
                  referenceType: TransactionReferenceType.promotion,
                  referenceId: promotion.id,
                  label: 'Advertisement: ${promotion.title}',
                ),
              );
            },
          ),
        // An expired ad is no longer shown, so there is nothing to suspend.
        if (canUpdate && phase != PromotionPhase.expired)
          AppButton.outline(
            text: isBlocked ? 'Restore Advertisement' : 'Suspend Advertisement',
            type: isBlocked ? .success : .danger,
            size: .small,
            fullWidth: false,
            onPressed: isSaving
                ? null
                : () => isBlocked
                      ? _restore(context, ref)
                      : _suspend(context, ref),
          ),
      ],
      children: [
        AdSummaryCard(promotion: promotion),
        _ScheduleSection(promotion: promotion),
        _CompanySection(promotion: promotion),
      ],
    );
  }
}

/// The advertising company.
class _CompanySection extends ConsumerWidget {
  const _CompanySection({required this.promotion});

  final PromotionModel promotion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canOpen = ref.can(PermissionResource.users, PermissionAction.read);
    final company = promotion.company;
    final userId = company?.userId ?? '';
    final phone = (company?.companyPhoneNumber ?? '').toE164(
      countryCode: company?.companyPhoneCode ?? '',
    );

    return AppDetailSection(
      title: 'Security Company',
      icon: Icons.business_outlined,
      trailing: userId.isBlank || !canOpen
          ? null
          : AppDetailLink(
              label: 'View',
              icon: Icons.open_in_new_rounded,
              onPressed: () => UserDetailsScreen.showAsSidebar(
                context: context,
                userId: userId,
              ),
            ),
      items: [
        (
          label: 'Company',
          value: promotion.companyDisplayName,
          icon: Icons.business_outlined,
        ),
        (
          label: 'Business Email',
          value: company?.businessEmail,
          icon: Icons.email_outlined,
        ),
        (label: 'Company Phone', value: phone, icon: Icons.phone_outlined),
      ],
    );
  }
}

class _ScheduleSection extends StatelessWidget {
  const _ScheduleSection({required this.promotion});

  final PromotionModel promotion;

  @override
  Widget build(BuildContext context) {
    final createdAt = promotion.createdAt;
    final days = promotion.durationDays;

    return AppDetailSection(
      title: 'Schedule & Fee',
      icon: Icons.event_outlined,
      items: [
        (
          label: 'Runs',
          value: promotion.runDatesLabel,
          icon: Icons.date_range_outlined,
        ),
        (
          label: 'Duration',
          value: '$days day${days == 1 ? '' : 's'}',
          icon: Icons.timelapse_rounded,
        ),
        (
          label: 'Advertisement Fee',
          value: promotion.amount.toUsdAmount,
          icon: Icons.payments_outlined,
        ),
        (
          label: 'Created On',
          value: createdAt == null
              ? null
              : '${createdAt.postDate} • ${createdAt.time12h}',
          icon: Icons.history_rounded,
        ),
      ],
    );
  }
}
