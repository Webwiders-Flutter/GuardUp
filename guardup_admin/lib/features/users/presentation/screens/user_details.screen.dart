import 'package:flutter/material.dart';

import '/features/admin_access/di/admin_access.providers.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_layout.dart';
import '/core/constants/app_spacing.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/services/launcher/app_launcher.service.dart';
import '/features/promotions/data/models/promotion_filters.model.dart';
import '/features/promotions/presentation/screens/promotions_management.screen.dart';
import '/features/users/data/models/user_model.dart';
import '/features/users/presentation/widgets/bodyguard_details.section.dart';
import '/features/bookings/data/enums/booking_party.enum.dart';
import '/features/bookings/data/models/booking_filters.model.dart';
import '/features/bookings/presentation/screens/bookings_management.screen.dart';
import '/features/transactions/data/models/transaction_filters.model.dart';
import '/features/transactions/presentation/screens/transactions_management.screen.dart';
import '/features/company_bodyguards/presentation/screens/company_bodyguards_management.screen.dart';
import '/features/users/di/users.providers.dart';
import '/core/extensions/riverpod.extension.dart';
import '/features/users/data/models/review_filters.model.dart';
import '/features/users/data/models/user_document.model.dart';
import '/features/users/presentation/controllers/user_review.controller.dart';
import '/features/users/presentation/controllers/users.controller.dart';
import '/features/users/presentation/widgets/review.widgets.dart';
import '/features/users/presentation/widgets/user_availability.section.dart';
import '/features/users/presentation/widgets/user_membership.section.dart';
import '/features/users/presentation/widgets/user_reviews_dialog.dart';
import '/features/users/presentation/widgets/user_bank_accounts.section.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/misc/app_avatar.dart';
import '/shared/widgets/sections/app_detail_page.dart';
import '/shared/widgets/feedbacks/widgets/app_file_viewer.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/app_detail_section.dart';
import '/shared/widgets/sections/app_detail_tile.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/state/app_state_view.dart';
import '/features/dashboard/presentation/screens/dashboard.screen.dart';
import '/features/users/presentation/screens/users_management.screen.dart';

/// Screen displaying complete profile, KYC documents, and management options for a user.
class UserDetailsScreen extends ConsumerWidget {
  /// Route segment under [UsersManagementScreen.route].
  static const path = 'detail/:id';

  /// Location of the details page for user [id].
  static String location(String id) =>
      '${UsersManagementScreen.route}/detail/$id';

  const UserDetailsScreen({
    super.key,
    required this.userId,
    this.asSidebar = false,
  });

  final String userId;
  final bool asSidebar;

  static Future<void> showAsSidebar({
    required BuildContext context,
    required String userId,
  }) {
    // Many lists link to an account (bookings, transactions, ...). Without the
    // Users permission the account cannot be opened from any of them.
    final session = ProviderScope.containerOf(context)
        .read(adminSessionControllerProvider)
        .value;
    if (session != null && !session.canView(PermissionResource.users)) {
      AppSnackbar.warning('Your role cannot view user accounts.');
      return Future.value();
    }
    return AppSidePanel.showDetails(
      context: context,
      title: 'User Details',
      body: UserDetailsScreen(userId: userId, asSidebar: true),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncUser = ref.watch(userDetailsProvider(userId));

    final body = asyncUser.when(
      skipLoadingOnReload: true,
      loading: () => const AppStateView(type: AppViewType.loading),
      error: (error, _) => AppStateView(
        type: AppViewType.error,
        message: 'Failed to load user details',
        subtitle: asyncUser.errorMessage,
        actionText: 'Retry',
        onAction: () => ref.invalidate(userDetailsProvider(userId)),
      ),
      data: (user) => _UserDetailsBody(user: user),
    );

    if (asSidebar) return body;

    return Scaffold(
      backgroundColor: context.colors.backgroundLight,
      appBar: AppAppBar.transparent(title: 'User Details'),
      body: body,
    );
  }
}

class _UserDetailsBody extends ConsumerStatefulWidget {
  const _UserDetailsBody({required this.user});

  final UserModel user;

  @override
  ConsumerState<_UserDetailsBody> createState() => _UserDetailsBodyState();
}

class _UserDetailsBodyState extends ConsumerState<_UserDetailsBody> {
  final ValueNotifier<bool> _isLoadingNotifier = ValueNotifier<bool>(false);

  UsersListKey get _params => (
    role: widget.user.role,
    status: widget.user.status,
    featuredOnly: false,
    expiredRequestsOnly: false,
  );

  bool get _canToggleFeatured =>
      (widget.user.role.isGuard && widget.user.bodyguard != null) ||
      (widget.user.role.isCompany && widget.user.company != null);

  bool get _isFeatured => widget.user.role.isGuard
      ? widget.user.bodyguard?.isFeatured == true
      : widget.user.role.isCompany
      ? widget.user.company?.isFeatured == true
      : false;

  UsersController get _controller =>
      ref.read(usersControllerProvider(_params).notifier);

  @override
  void dispose() {
    _isLoadingNotifier.dispose();
    super.dispose();
  }

  UserReviewController get _reviewController =>
      ref.read(userReviewControllerProvider(widget.user.id).notifier);

  String get _userName => widget.user.name.isNotEmpty
      ? widget.user.name
      : (widget.user.company?.companyName ?? widget.user.email);

  /// Shown only once every document is approved.
  Future<void> _onApproveProfile() async {
    await _reviewController.approveUser();
    if (mounted) {
      ref
          .read(userReviewControllerProvider(widget.user.id))
          .handleResult(
            successMessage: '$_userName has been approved successfully',
            fallbackErrorMessage: 'Failed to approve user',
          );
    }
  }

  /// Rejects the profile with a reason (stored on the user). The user stays
  /// in the system with status REJECTED and is notified.
  Future<void> _onRejectProfile() async {
    final result = await AppPopup.showRejectWithReason(
      context,
      title: 'Reject $_userName',
      message:
          'The user will be notified with this reason. Their account is kept.',
      confirmLabel: 'Reject Profile',
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm || reason == null || !mounted) {
      return;
    }

    await _reviewController.rejectUser(reason);
    if (mounted) {
      ref
          .read(userReviewControllerProvider(widget.user.id))
          .handleResult(
            successMessage: '$_userName has been rejected',
            fallbackErrorMessage: 'Failed to reject user',
          );
    }
  }

  Future<void> _onToggleBlock(bool block) async {
    final result = block
        ? await AppPopup.showBlockConfirmation(context, itemName: _userName)
        : await AppPopup.showUnblockConfirmation(context, itemName: _userName);

    if (result?.action == PopupAction.confirm && mounted) {
      _isLoadingNotifier.value = true;
      try {
        final saved = await _controller.toggleBlock(widget.user.id, block);

        if (mounted) {
          AppSnackbar.show(
            message: !saved
                ? 'Failed to update user status'
                : block
                ? '$_userName has been blocked'
                : '$_userName has been unblocked',
            type: !saved || block ? SnackbarType.error : SnackbarType.success,
          );
        }
      } catch (_) {
        if (mounted) {
          AppSnackbar.show(
            message: 'Failed to update user status',
            type: SnackbarType.error,
          );
        }
      } finally {
        _isLoadingNotifier.value = false;
      }
    }
  }

  Future<void> _onToggleFeatured() async {
    final next = !_isFeatured;
    _isLoadingNotifier.value = true;
    try {
      await _controller.toggleFeatured(user: widget.user, isFeatured: next);
      if (mounted) {
        AppSnackbar.show(
          message: next
              ? '$_userName marked as featured'
              : '$_userName removed from featured',
          type: SnackbarType.success,
        );
      }
    } catch (_) {
      if (mounted) {
        AppSnackbar.show(
          message: 'Failed to update featured status',
          type: SnackbarType.error,
        );
      }
    } finally {
      _isLoadingNotifier.value = false;
    }
  }

  Future<void> _onDelete() async {
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: _userName,
    );

    if (result?.action == PopupAction.confirm && mounted) {
      _isLoadingNotifier.value = true;
      try {
        final deleted = await _controller.deleteRecord(widget.user.id);

        if (mounted && !deleted) {
          AppSnackbar.show(
            message: 'Failed to delete user',
            type: SnackbarType.error,
          );
        } else if (mounted) {
          AppSnackbar.show(
            message: '$_userName deleted successfully',
            type: SnackbarType.success,
          );
          if (Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          } else {
            context.go(DashboardScreen.route);
          }
        }
      } catch (_) {
        if (mounted) {
          AppSnackbar.show(
            message: 'Failed to delete user',
            type: SnackbarType.error,
          );
        }
      } finally {
        _isLoadingNotifier.value = false;
      }
    }
  }

  void _navigateToCompanyBodyguards(BuildContext context) {
    final company = widget.user.company;
    if (company == null) return;
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    context.go(
      CompanyBodyguardsManagementScreen.location(
        CompanyBodyguardsManagementScreen.defaultStatus,
      ),
      extra: (companyId: company.id, companyName: company.companyName),
    );
  }

  /// The bookings this user is a party to: a customer's own bookings, a
  /// company's bookings (`companies.id`) or a guard's assignments
  /// (`bodyguards.id`). Null for admins and for a role profile not loaded.
  BookingPartyFilter? get _bookingPartyFilter {
    final user = widget.user;
    final role = user.role;
    if (role.isCustomer) {
      return BookingPartyFilter(
        party: BookingParty.customer,
        id: user.id,
        name: _userName,
      );
    }
    if (role.isCompany && user.company != null) {
      return BookingPartyFilter(
        party: BookingParty.company,
        id: user.company!.id,
        name: _userName,
      );
    }
    if (role.isGuard && user.bodyguard != null) {
      return BookingPartyFilter(
        party: BookingParty.bodyguard,
        id: user.bodyguard!.id,
        name: _userName,
      );
    }
    return null;
  }

  void _navigateToBookings(BuildContext context, BookingPartyFilter filter) {
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    context.go(BookingsManagementScreen.route, extra: filter);
  }

  void _navigateToTransactions(BuildContext context) {
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    context.go(
      TransactionsManagementScreen.route,
      extra: TransactionScopeFilter(
        userId: widget.user.id,
        label: 'User: $_userName',
      ),
    );
  }

  void _navigateToAds(BuildContext context) {
    final company = widget.user.company;
    if (company == null) return;
    // This panel may sit on another one (an ad's details): close them all.
    Navigator.of(
      context,
      rootNavigator: true,
    ).popUntil((route) => route is! PopupRoute);
    context.go(
      PromotionsManagementScreen.route,
      extra: PromotionCompanyFilter(id: company.id, name: _userName),
    );
  }

  UserReviewsKey? get _reviewsKey {
    final user = widget.user;
    if (user.role.isCompany && user.company != null) {
      return (bodyguardId: null, companyId: user.company!.id, customerId: null);
    }
    if (user.role.isGuard && user.bodyguard != null) {
      return (
        bodyguardId: user.bodyguard!.id,
        companyId: null,
        customerId: null,
      );
    }
    if (user.role.isCustomer) {
      return (bodyguardId: null, companyId: null, customerId: user.id);
    }
    return null;
  }

  /// Buttons to what the account has done on the platform. An account that was
  /// never approved has nothing there yet.
  List<Widget> get _links {
    final user = widget.user;
    if (!user.status.wasApproved) return const [];
    final isCompany = user.role.isCompany && user.company != null;
    final bookingPartyFilter = _bookingPartyFilter;
    final reviewsKey = _reviewsKey;
    final canViewUsers = ref.can(
      PermissionResource.users,
      PermissionAction.read,
    );
    final canViewAds = ref.can(
      PermissionResource.promotions,
      PermissionAction.read,
    );
    final canViewBookings = ref.can(
      PermissionResource.bookings,
      PermissionAction.read,
    );
    final canViewReviews = ref.can(
      PermissionResource.reviews,
      PermissionAction.read,
    );
    final canViewTransactions = ref.can(
      PermissionResource.transactions,
      PermissionAction.read,
    );
    return [
      if (isCompany) ...[
        if (canViewUsers)
          AppDetailLink(
            label: 'See Bodyguards',
            icon: Icons.groups_outlined,
            onPressed: () => _navigateToCompanyBodyguards(context),
          ),
        if (canViewAds)
          AppDetailLink(
            label: 'See Advertisements',
            icon: Icons.campaign_outlined,
            onPressed: () => _navigateToAds(context),
          ),
      ],
      if (canViewBookings && bookingPartyFilter != null)
        AppDetailLink(
          label: 'See Bookings',
          icon: Icons.calendar_month_outlined,
          onPressed: () => _navigateToBookings(context, bookingPartyFilter),
        ),
      if (canViewReviews && reviewsKey != null)
        AppDetailLink(
          label: 'Show Reviews',
          icon: Icons.reviews_outlined,
          onPressed: () => UserReviewsDialog.show(
            context: context,
            title: '$_userName — Reviews',
            reviewsKey: reviewsKey,
          ),
        ),
      if (canViewTransactions && !user.role.isStaff)
        AppDetailLink(
          label: 'See Transactions',
          icon: Icons.receipt_long_outlined,
          onPressed: () => _navigateToTransactions(context),
        ),
    ];
  }

  List<Widget> _actions({required bool isBusy, required bool canApprove}) {
    final status = widget.user.status;
    final canUpdate = ref.can(
      PermissionResource.users,
      PermissionAction.update,
    );
    final canDelete = ref.can(
      PermissionResource.users,
      PermissionAction.delete,
    );

    if (status.isPendingApproval) {
      if (!canUpdate) return const [];
      return [
        AppButton.outline(
          text: 'Reject Profile',
          type: .danger,
          size: .small,
          fullWidth: false,
          onPressed: isBusy ? null : _onRejectProfile,
        ),
        AppButton(
          text: 'Approve Profile',
          tooltip: canApprove ? null : context.l10n.reviewApproveBlocked,
          type: .success,
          size: .small,
          fullWidth: false,
          onPressed: isBusy || !canApprove ? null : _onApproveProfile,
        ),
      ];
    }
    if (!status.isApproved && !status.isBlocked) return const [];

    return [
      // Only an approved profile is listed; a leftover flag can be removed.
      if (canUpdate && _canToggleFeatured && (status.isApproved || _isFeatured))
        AppButton.outline(
          text: _isFeatured ? 'Remove Featured' : 'Mark as Featured',
          leading: Icon(
            _isFeatured ? Icons.star_rounded : Icons.star_outline_rounded,
            size: AppLayout.iconSm,
          ),
          size: .small,
          fullWidth: false,
          onPressed: isBusy ? null : _onToggleFeatured,
        ),
      if (canUpdate)
        AppButton.outline(
          text: status.isBlocked ? 'Unblock User' : 'Block User',
          type: status.isBlocked ? .success : .warning,
          size: .small,
          fullWidth: false,
          onPressed: isBusy ? null : () => _onToggleBlock(!status.isBlocked),
        ),
      if (canDelete)
        AppButton.outline(
          text: 'Delete User',
          type: .danger,
          size: .small,
          fullWidth: false,
          onPressed: isBusy ? null : _onDelete,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final status = user.status;
    final documents = user.documents ?? const <UserDocumentModel>[];
    final approved = documents
        .where((doc) => doc.verificationStatus.isVerified)
        .length;
    final canApprove = approved == documents.length;
    final isReviewing = ref
        .watch(userReviewControllerProvider(user.id))
        .isLoading;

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

    final documentsSection = user.role.isCustomer
        ? null
        : _UserDocumentsSection(user: user);
    // While the application is open, the documents are what the admin came for.
    final reviewing = status.isPendingApproval || status.isRejected;
    final serviceNames =
        user.serviceListData
            ?.map((s) => s.name)
            .where((n) => n.isNotEmpty)
            .toList() ??
        const <String>[];

    return ValueListenableBuilder<bool>(
      valueListenable: _isLoadingNotifier,
      builder: (context, isLoading, _) => AppDetailPage(
        actionsNote: note,
        actions: _actions(
          isBusy: isLoading || isReviewing,
          canApprove: canApprove,
        ),
        children: [
          _UserHeader(user: user, links: _links),
          UserMembershipSection(userId: user.id),
          if (reviewing) ?documentsSection,
          if (user.role.isGuard && user.bodyguard != null)
            BodyguardDetailsSection(
              bodyguard: user.bodyguard!,
              services: serviceNames,
            )
          else if (user.role.isCompany)
            ?_companyAbout(context, user),
          if (user.role.isGuard || user.availabilities?.isNotEmpty == true)
            UserAvailabilitySection(availabilities: user.availabilities),
          if (!user.role.isCustomer) UserBankAccountsSection(user: user),
          if (!reviewing) ?documentsSection,
        ],
      ),
    );
  }
}

class _UserHeader extends StatelessWidget {
  const _UserHeader({required this.user, required this.links});

  final UserModel user;
  final List<Widget> links;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final companyName = user.company?.companyName ?? '';
    // A company is known by its name; the person behind it is listed below.
    final title = user.role.isCompany && companyName.isNotBlank
        ? companyName
        : (user.name.isNotBlank ? user.name : user.email);
    final phone = (user.phoneNumber ?? '').toE164(countryCode: user.phoneCode);
    final photo = user.profileImageUrl;
    final isFeatured = user.role.isGuard
        ? user.bodyguard?.isFeatured == true
        : user.role.isCompany && user.company?.isFeatured == true;
    final reason = user.rejectionReason?.trim() ?? '';
    final createdAt = user.createdAt;
    final gender = user.gender;

    final company = user.company;
    final companyType = company?.companyType;
    final years = company?.experienceYears ?? 0;
    final bodyguard = user.bodyguard;

    return AppDetailHeader(
      title: title,
      copyValue: user.id,
      stats: [
        if (user.role.isGuard && bodyguard != null)
          ...BodyguardDetailsSection.stats(bodyguard),
        if (user.role.isCompany) ...[
          (
            label: 'Company type',
            value: companyType?.label(context.l10n) ?? 'Not set',
            icon: companyType?.icon ?? Icons.category_outlined,
          ),
          (
            label: 'Experience',
            value: years > 0
                ? '$years ${years == 1 ? 'year' : 'years'}'
                : 'Under 1 year',
            icon: Icons.workspace_premium_outlined,
          ),
          (
            label: 'Rating',
            value: (company?.rating ?? 0) > 0
                ? '${company!.rating.toStringAsFixed(1)} (${company.reviewCount})'
                : 'Not rated',
            icon: Icons.star_outline_rounded,
          ),
          (
            label: 'Contact person',
            value: user.name.isNotBlank ? user.name : 'Not set',
            icon: Icons.person_outline,
          ),
        ],
      ],
      leading: photo == null
          ? AppAvatar(name: title, size: AppLayout.detailAvatarSize)
          : ClipOval(
              child: AppImage(
                type: AppImageType.network,
                imageUrl: photo,
                width: AppLayout.detailAvatarSize,
                height: AppLayout.detailAvatarSize,
                fit: BoxFit.cover,
                onTap: () => AppFileViewer.show(
                  context: context,
                  title: '$title — Photo',
                  fileUrl: photo,
                ),
              ),
            ),
      chips: [
        AppChip(
          color: user.status.color(context),
          title: user.status.label(context.l10n),
          icon: user.status.icon,
          size: AppChipSize.small,
        ),
        AppChip(
          color: user.role.color(context),
          title: user.role.label(context.l10n),
          icon: user.role.icon,
          size: AppChipSize.small,
        ),
        if (isFeatured)
          AppChip(
            color: colors.primary,
            title: 'Featured',
            icon: Icons.star_rounded,
            size: AppChipSize.small,
          ),
      ],
      meta: [
        if (createdAt != null) 'Registered ${createdAt.readableDate}',
        if (!user.role.isCompany && gender != null) gender.label(context.l10n),
      ].join('  ·  '),
      contacts: [
        if (phone.isNotEmpty) ...[
          AppDetailContact(
            label: phone,
            icon: Icons.phone_outlined,
            onPressed: () => AppLauncher.callPhone(phone),
          ),
          AppDetailContact(
            label: 'WhatsApp',
            icon: Icons.chat_outlined,
            onPressed: () => AppLauncher.openWhatsApp(phone: phone),
          ),
        ],
        if (user.email.isNotBlank)
          AppDetailContact(
            label: user.email,
            icon: Icons.email_outlined,
            onPressed: () => AppLauncher.sendEmail(email: user.email),
          ),
      ],
      notes: [
        if (reason.isNotEmpty)
          RejectionReasonNote(
            label: 'Profile rejection reason',
            reason: reason,
          ),
      ],
      links: links,
    );
  }
}

/// Contacts, bio and services of a company; null when it has none, so the page
/// leaves no gap for it.
Widget? _companyAbout(BuildContext context, UserModel user) {
  // Left out when it repeats the account email in the header.
  final businessEmail = user.company?.businessEmail?.trim() ?? '';
  final otherEmail = businessEmail == user.email.trim() ? '' : businessEmail;
  final companyPhone = (user.company?.companyPhoneNumber ?? '').toE164(
    countryCode: user.company?.companyPhoneCode ?? '+91',
  );
  final bio = user.company?.bio?.trim() ?? '';
  final address = user.company?.address?.trim() ?? '';
  final latitude = user.company?.latitude;
  final longitude = user.company?.longitude;
  final hasMap = latitude != null && longitude != null;
  final services =
      user.serviceListData
          ?.map((s) => s.name)
          .where((n) => n.isNotEmpty)
          .toList() ??
      const <String>[];

  if (companyPhone.isEmpty &&
      otherEmail.isEmpty &&
      address.isEmpty &&
      !hasMap &&
      bio.isEmpty &&
      services.isEmpty) {
    return null;
  }

  return AppDetailSection(
    title: 'About',
    icon: Icons.business_outlined,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        if (address.isNotEmpty || hasMap)
          AppDetailTile(
            label: 'Address',
            value: address.isNotEmpty ? address : 'Pinned on the map',
            icon: Icons.location_on_outlined,
            trailing: hasMap
                ? AppDetailLink(
                    label: 'Open in Google Maps',
                    icon: Icons.map_outlined,
                    onPressed: () =>
                        AppLauncher.openGoogleMaps(latitude, longitude),
                  )
                : null,
          ),
        if (companyPhone.isNotEmpty)
          AppDetailTile(
            label: 'Company Phone',
            value: companyPhone,
            icon: Icons.phone_in_talk_outlined,
            onTap: () => AppLauncher.callPhone(companyPhone),
            isCopyable: true,
          ),
        if (otherEmail.isNotEmpty)
          AppDetailTile(
            label: 'Business Email',
            value: otherEmail,
            icon: Icons.email_outlined,
            onTap: () => AppLauncher.sendEmail(email: otherEmail),
            isCopyable: true,
          ),
        if (bio.isNotEmpty)
          AppDetailTile(
            label: 'Bio',
            value: bio,
            icon: Icons.description_outlined,
            showMore: true,
            maxLines: 3,
          ),
        if (services.isNotEmpty)
          ProfileChipGroup(
            title: 'Services',
            values: services,
            color: context.colors.primary,
          ),
      ],
    ),
  );
}

class _UserDocumentsSection extends ConsumerWidget {
  const _UserDocumentsSection({required this.user});

  final UserModel user;

  Future<void> _onApproveDocument(
    BuildContext context,
    WidgetRef ref,
    UserDocumentModel doc,
    String title,
  ) async {
    await ref
        .read(userReviewControllerProvider(user.id).notifier)
        .approveDocument(doc.id);
    if (context.mounted) {
      ref
          .read(userReviewControllerProvider(user.id))
          .handleResult(
            successMessage: '$title approved',
            fallbackErrorMessage: 'Failed to approve document',
          );
    }
  }

  /// Rejecting any document also moves the user to REJECTED.
  Future<void> _onRejectDocument(
    BuildContext context,
    WidgetRef ref,
    UserDocumentModel doc,
    String title,
  ) async {
    final userName = user.name.isNotEmpty
        ? user.name
        : (user.company?.companyName ?? user.email);
    final isResubmit =
        doc.verificationStatus.isResubmitted ||
        doc.verificationStatus.isResubmitRejected ||
        user.status.isApproved;
    final result = await AppPopup.showRejectWithReason(
      context,
      title: 'Reject $title',
      message: isResubmit
          ? 'The reason is saved on this document and $userName will be notified. Their active profile status is not affected.'
          : 'The reason is saved on this document. Rejecting a document also '
                'rejects $userName\'s profile.',
      confirmLabel: 'Reject Document',
    );
    final reason = result?.data;
    if (result?.action != PopupAction.confirm ||
        reason == null ||
        !context.mounted) {
      return;
    }

    await ref
        .read(userReviewControllerProvider(user.id).notifier)
        .rejectDocument(doc.id, reason, isResubmit: isResubmit);
    if (context.mounted) {
      ref
          .read(userReviewControllerProvider(user.id))
          .handleResult(
            successMessage: '$title rejected',
            fallbackErrorMessage: 'Failed to reject document',
          );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DocumentReviewList(
      documents: user.documents ?? const [],
      canReview:
          !user.status.isBlocked &&
          !user.status.isDeleted &&
          ref.can(PermissionResource.users, PermissionAction.update),
      isReviewing: ref.watch(userReviewControllerProvider(user.id)).isLoading,
      emptyMessage: 'User has not uploaded any verification credentials yet.',
      onApprove: (doc, title) => _onApproveDocument(context, ref, doc, title),
      onReject: (doc, title) => _onRejectDocument(context, ref, doc, title),
    );
  }
}
