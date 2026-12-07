import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/layout.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/promotion.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/sections/app_detail_section.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../data/enums/promotion_phase.enum.dart';
import '../../data/models/promotion.model.dart';
import '../../di/promotion.providers.dart';
import '../widgets/promo_banner.widget.dart';
import '../widgets/promotion_status_chip.widget.dart';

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
    return AppSidePanel.show<void>(
      context: context,
      title: 'Ad Details',
      subtitle: 'Banner, schedule, fee and company',
      size: AppSidePanelSize.details,
      showFooter: false,
      body: PromotionDetailsScreen(promotionId: promotionId),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncPromotion = ref.watch(promotionDetailsProvider(promotionId));

    final body = asyncPromotion.when(
      skipLoadingOnReload: true,
      loading: () => const AppStateView(type: AppViewType.loading),
      error: (_, _) => AppStateView(
        type: AppViewType.error,
        message: 'Failed to load ad details',
        subtitle: asyncPromotion.errorMessage,
        actionText: 'Retry',
        onAction: () => ref.invalidate(promotionDetailsProvider(promotionId)),
      ),
      data: (promotion) => ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _Banner(promotion: promotion),
          AppSpacing.md.h,
          _ActionsCard(promotion: promotion),
          AppSpacing.md.h,
          _CompanySection(promotion: promotion),
          AppSpacing.md.h,
          _ScheduleSection(promotion: promotion),
          AppSpacing.xxxl.h,
        ],
      ),
    );

    return SizedBox(height: context.screenHeight, child: body);
  }
}

/// The ad as customers see it; "Book Now" opens the company, as it does there.
class _Banner extends StatelessWidget {
  const _Banner({required this.promotion});

  final PromotionModel promotion;

  @override
  Widget build(BuildContext context) {
    final userId = promotion.company?.userId;

    return AspectRatio(
      aspectRatio: 16 / 9,
      child: PromoBanner(
        image: AppImage.network(
          imageUrl: promotion.bannerUrl,
          width: double.infinity,
          height: double.infinity,
        ),
        title: promotion.title,
        description: promotion.description,
        companyName: promotion.company == null
            ? null
            : promotion.companyDisplayName,
        onBookNow: userId == null
            ? null
            : () => UserDetailsScreen.showAsSidebar(
                context: context,
                userId: userId,
              ),
      ),
    );
  }
}

/// Status, full description and the suspend / restore action.
class _ActionsCard extends ConsumerWidget {
  const _ActionsCard({required this.promotion});

  final PromotionModel promotion;

  Future<void> _suspend(BuildContext context, WidgetRef ref) async {
    final result = await AppPopup.showRejectWithReason(
      context,
      title: 'Suspend ad',
      message:
          'Customers will stop seeing "${promotion.title}" and the company '
          'cannot edit or switch it. The company is notified with the reason.',
      confirmLabel: 'Suspend',
      hintText: 'Explain why this ad is being suspended',
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm || reason == null) return;
    if (!context.mounted) return;

    final provider = promotionStatusControllerProvider(promotion.id);
    final saved = await ref.read(provider.notifier).suspend(reason);
    if (context.mounted) _report(ref, saved, 'Ad suspended');
  }

  Future<void> _restore(BuildContext context, WidgetRef ref) async {
    final result = await AppPopup.show(
      context: context,
      title: 'Restore ad',
      message:
          '"${promotion.title}" will be switched on again and the company is '
          'notified. Its dates do not change.',
      icon: Icons.lock_open_rounded,
    );
    if (result?.action != PopupAction.confirm || !context.mounted) return;

    final provider = promotionStatusControllerProvider(promotion.id);
    final saved = await ref.read(provider.notifier).restore();
    if (context.mounted) _report(ref, saved, 'Ad restored');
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
    final colors = context.colors;
    final isSaving = ref
        .watch(promotionStatusControllerProvider(promotion.id))
        .isLoading;
    final phase = promotion.phaseOn(DateTime.now());
    final description = promotion.description ?? '';

    return QuickContainer(
      p: AppSpacing.lg,
      radius: AppRadius.lg,
      color: colors.surface,
      border: Border.all(color: colors.borderLight.withValues(alpha: 0.7)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PromotionStatusChip(promotion: promotion),
          if (description.isNotBlank) ...[
            AppSpacing.sm.h,
            Text(
              description,
              style: context.textTheme.bodyMedium?.colour(
                colors.onSurfaceSecondary,
              ),
            ),
          ],
          if (promotion.suspensionReason case final reason?) ...[
            AppSpacing.md.h,
            Text(
              'Suspension reason: $reason',
              style: context.textTheme.bodyMedium?.colour(colors.error),
            ),
          ],
          // An expired ad is no longer shown, so there is nothing to suspend.
          if (phase != PromotionPhase.expired) ...[
            AppSpacing.md.h,
            AppButton.outline(
              text: promotion.status.isBlocked ? 'Restore Ad' : 'Suspend Ad',
              type: promotion.status.isBlocked ? .success : .danger,
              size: .small,
              fullWidth: false,
              onPressed: isSaving
                  ? null
                  : () => promotion.status.isBlocked
                        ? _restore(context, ref)
                        : _suspend(context, ref),
            ),
          ],
        ],
      ),
    );
  }
}

/// The advertising company; tapping the card opens its details.
class _CompanySection extends StatelessWidget {
  const _CompanySection({required this.promotion});

  final PromotionModel promotion;

  @override
  Widget build(BuildContext context) {
    final company = promotion.company;
    final userId = company?.userId ?? '';
    final phone = (company?.companyPhoneNumber ?? '').toE164(
      countryCode: company?.companyPhoneCode ?? '',
    );
    final VoidCallback? open = userId.isBlank
        ? null
        : () =>
              UserDetailsScreen.showAsSidebar(context: context, userId: userId);

    return InkWell(
      onTap: open,
      borderRadius: AppRadius.lgRadius,
      child: AppDetailSection(
        title: 'Security Company',
        subtitle: 'Who bought this ad',
        icon: Icons.business_outlined,
        trailing: open == null
            ? null
            : AppButton.outline(
                text: 'View',
                size: .small,
                type: .primary,
                fullWidth: false,
                trailing: const Icon(
                  Icons.open_in_new_rounded,
                  size: AppSpacing.md,
                ),
                onPressed: open,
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
      ),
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
      subtitle: 'When the ad runs and what was charged',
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
          label: 'Ad Fee',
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
