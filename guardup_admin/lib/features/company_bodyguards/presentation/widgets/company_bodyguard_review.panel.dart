import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_layout.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/features/company_bodyguards/di/company_bodyguards.providers.dart';
import '/features/company_bodyguards/presentation/controllers/company_bodyguard_review.controller.dart';
import '/features/users/data/models/bodyguard.model.dart';
import '/features/users/data/models/user_document.model.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/features/users/presentation/widgets/bodyguard_details.section.dart';
import '/features/users/presentation/widgets/review.widgets.dart';
import '/features/users/presentation/widgets/user_availability.section.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/sections/app_detail_page.dart';
import '/shared/widgets/state/app_state_view.dart';
import 'company_bodyguard_avatar.widget.dart';

/// Side panel to review one company-managed bodyguard, with the same review
/// flow as a user's application (UserDetailsScreen), except that company
/// bodyguards are never blocked: only approve, reject and delete.
///
/// - Pending: review each document, then approve (only once every document
///   is approved) or reject the bodyguard with a reason.
/// - Rejected: documents stay reviewable; the company fixes and resubmits.
///   Rejecting a document rejects the bodyguard; approving the last rejected
///   one sends it back to pending (database triggers).
/// - Approved: delete.
class CompanyBodyguardReviewPanel extends ConsumerWidget {
  const CompanyBodyguardReviewPanel({
    super.key,
    required this.bodyguardId,
    this.showCompanyLink = true,
  });

  final String bodyguardId;

  /// Off when opened from the company's own details.
  final bool showCompanyLink;

  static Future<void> show({
    required BuildContext context,
    required String bodyguardId,
    bool showCompanyLink = true,
  }) {
    return AppSidePanel.showDetails(
      context: context,
      title: 'Company Bodyguard',
      body: CompanyBodyguardReviewPanel(
        bodyguardId: bodyguardId,
        showCompanyLink: showCompanyLink,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = companyBodyguardDetailsProvider(bodyguardId);
    final asyncBodyguard = ref.watch(provider);

    return asyncBodyguard.when(
      skipLoadingOnReload: true,
      loading: () => const AppStateView(type: AppViewType.loading),
      error: (_, _) => AppStateView(
        type: AppViewType.error,
        message: 'Failed to load bodyguard',
        subtitle: asyncBodyguard.errorMessage,
        actionText: 'Retry',
        onAction: () => ref.invalidate(provider),
      ),
      data: (bodyguard) =>
          _ReviewBody(bodyguard: bodyguard, showCompanyLink: showCompanyLink),
    );
  }
}

class _ReviewBody extends ConsumerWidget {
  const _ReviewBody({required this.bodyguard, required this.showCompanyLink});

  final BodyguardModel bodyguard;
  final bool showCompanyLink;

  String get _name => bodyguard.name.isNotEmpty ? bodyguard.name : 'Bodyguard';

  CompanyBodyguardReviewController _controller(WidgetRef ref) =>
      ref.read(companyBodyguardReviewControllerProvider(bodyguard.id).notifier);

  bool _report(WidgetRef ref, String success, String failure) {
    return ref
        .read(companyBodyguardReviewControllerProvider(bodyguard.id))
        .handleResult(successMessage: success, fallbackErrorMessage: failure);
  }

  /// Enabled only once every document is approved.
  Future<void> _onApprove(BuildContext context, WidgetRef ref) async {
    await _controller(ref).approve();
    if (context.mounted) {
      _report(ref, '$_name has been approved', 'Failed to approve bodyguard');
    }
  }

  Future<void> _onReject(BuildContext context, WidgetRef ref) async {
    final result = await AppPopup.showRejectWithReason(
      context,
      title: 'Reject $_name',
      message: 'The company will be notified with this reason.',
      confirmLabel: 'Reject Bodyguard',
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm ||
        reason == null ||
        !context.mounted) {
      return;
    }
    await _controller(ref).reject(reason);
    if (context.mounted) {
      _report(ref, '$_name has been rejected', 'Failed to reject bodyguard');
    }
  }

  Future<void> _onToggleFeatured(BuildContext context, WidgetRef ref) async {
    final next = !bodyguard.isFeatured;
    await _controller(ref).toggleFeatured(next);
    if (context.mounted) {
      _report(
        ref,
        next ? '$_name marked as featured' : '$_name removed from featured',
        'Failed to update featured status',
      );
    }
  }

  Future<void> _onDelete(BuildContext context, WidgetRef ref) async {
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: _name,
    );
    if (result?.action != PopupAction.confirm || !context.mounted) return;

    await _controller(ref).delete();
    if (!context.mounted) return;
    final deleted = _report(
      ref,
      '$_name deleted successfully',
      'Failed to delete bodyguard',
    );
    if (deleted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _onApproveDocument(
    BuildContext context,
    WidgetRef ref,
    UserDocumentModel doc,
    String title,
  ) async {
    await _controller(ref).approveDocument(doc.id);
    if (context.mounted) {
      _report(ref, '$title approved', 'Failed to approve document');
    }
  }

  /// Rejecting any document also moves the bodyguard to REJECTED.
  Future<void> _onRejectDocument(
    BuildContext context,
    WidgetRef ref,
    UserDocumentModel doc,
    String title,
  ) async {
    final isResubmit =
        doc.verificationStatus.isResubmitted ||
        doc.verificationStatus.isResubmitRejected ||
        bodyguard.status.isApproved;
    final result = await AppPopup.showRejectWithReason(
      context,
      title: 'Reject $title',
      message: isResubmit
          ? 'The reason is saved on this document and the company will be notified. The bodyguard\'s active status is not affected.'
          : 'The reason is saved on this document. Rejecting a document also '
                'rejects $_name.',
      confirmLabel: 'Reject Document',
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm ||
        reason == null ||
        !context.mounted) {
      return;
    }
    await _controller(ref)
        .rejectDocument(doc.id, reason, isResubmit: isResubmit);
    if (context.mounted) {
      _report(ref, '$title rejected', 'Failed to reject document');
    }
  }

  /// Same actions per status as a user's details, without block / unblock.
  List<Widget> _actions(
    BuildContext context,
    WidgetRef ref, {
    required bool isBusy,
    required bool canApprove,
  }) {
    final status = bodyguard.status;

    if (status.isPendingApproval) {
      return [
        AppButton.outline(
          text: 'Reject Bodyguard',
          type: .danger,
          size: .small,
          fullWidth: false,
          onPressed: isBusy ? null : () => _onReject(context, ref),
        ),
        AppButton(
          text: 'Approve Bodyguard',
          tooltip: canApprove ? null : context.l10n.reviewApproveBlocked,
          type: .success,
          size: .small,
          fullWidth: false,
          onPressed: isBusy || !canApprove
              ? null
              : () => _onApprove(context, ref),
        ),
      ];
    }
    // BLOCKED only exists on rows blocked before blocking was removed.
    if (!status.isApproved && !status.isBlocked) return const [];

    return [
      if (status.isApproved || bodyguard.isFeatured)
        AppButton.outline(
          text: bodyguard.isFeatured ? 'Remove Featured' : 'Mark as Featured',
          leading: Icon(
            bodyguard.isFeatured
                ? Icons.star_rounded
                : Icons.star_outline_rounded,
            size: AppLayout.iconSm,
          ),
          size: .small,
          fullWidth: false,
          onPressed: isBusy ? null : () => _onToggleFeatured(context, ref),
        ),
      AppButton.outline(
        text: 'Delete Bodyguard',
        type: .danger,
        size: .small,
        fullWidth: false,
        onPressed: isBusy ? null : () => _onDelete(context, ref),
      ),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final status = bodyguard.status;
    final isBusy = ref
        .watch(companyBodyguardReviewControllerProvider(bodyguard.id))
        .isLoading;
    final reason = bodyguard.rejectionReason?.trim() ?? '';
    final company = bodyguard.company;
    final companyName = company?.companyName?.trim() ?? '';
    final serviceNames =
        bodyguard.services
            ?.map((s) => s.name)
            .where((n) => n.isNotEmpty)
            .toList() ??
        const <String>[];
    final documents = bodyguard.documents ?? const <UserDocumentModel>[];
    final approved = documents
        .where((doc) => doc.verificationStatus.isVerified)
        .length;
    final canApprove = approved == documents.length;

    final note = status.isPendingApproval
        ? (canApprove
              ? context.l10n.reviewReadyToApprove
              : context.l10n.reviewDocumentsProgress(
                  approved,
                  documents.length,
                ))
        : status.isRejected
        ? context.l10n.reviewWaitingResubmission
        : status.isIncomplete
        ? context.l10n.reviewNotSubmitted
        : null;

    final documentsSection = DocumentReviewList(
      documents: documents,
      canReview: !status.isBlocked && !status.isDeleted,
      isReviewing: isBusy,
      emptyMessage: 'The company has not uploaded any documents yet.',
      onApprove: (doc, title) => _onApproveDocument(context, ref, doc, title),
      onReject: (doc, title) => _onRejectDocument(context, ref, doc, title),
    );
    final reviewing = status.isPendingApproval || status.isRejected;

    return AppDetailPage(
      actionsNote: note,
      actions: _actions(context, ref, isBusy: isBusy, canApprove: canApprove),
      children: [
        AppDetailHeader(
          title: _name,
          stats: BodyguardDetailsSection.stats(bodyguard),
          leading: CompanyBodyguardAvatar(
            bodyguard: bodyguard,
            size: AppLayout.detailAvatarSize,
          ),
          chips: [
            AppChip(
              title: status.label(),
              color: status.color(context),
              icon: status.icon,
              size: AppChipSize.small,
            ),
            if (bodyguard.isFeatured)
              AppChip(
                title: 'Featured',
                color: colors.primary,
                icon: Icons.star_rounded,
                size: AppChipSize.small,
              ),
            if (!bodyguard.isActive)
              AppChip(
                title: 'Switched off by company',
                color: colors.onSurfaceSecondary,
                size: AppChipSize.small,
              ),
          ],
          meta: companyName.isEmpty ? null : 'Bodyguard of $companyName',
          notes: [
            if (reason.isNotEmpty)
              RejectionReasonNote(label: 'Rejection reason', reason: reason),
          ],
          links: [
            if (showCompanyLink && company != null)
              AppDetailLink(
                label: 'View Company',
                icon: Icons.business_outlined,
                onPressed: () => UserDetailsScreen.showAsSidebar(
                  context: context,
                  userId: company.userId,
                ),
              ),
          ],
        ),
        if (reviewing) documentsSection,
        BodyguardDetailsSection(bodyguard: bodyguard, services: serviceNames),
        UserAvailabilitySection(availabilities: bodyguard.availabilities),
        if (!reviewing) documentsSection,
      ],
    );
  }
}
