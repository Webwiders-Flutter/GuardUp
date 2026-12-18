import 'package:guardup_admin/features/users/presentation/controllers/users.controller.dart';
import 'package:guardup_admin/shared/widgets/buttons/app_button.dart';
import 'package:guardup_admin/shared/widgets/table/table_models.dart';
import 'package:flutter_riverpod/misc.dart';

import '/features/users/presentation/screens/user_details.screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/users/data/enums/user_role.enum.dart';
import '/features/users/data/enums/user_status.enum.dart';
import '/features/users/data/models/user_model.dart';
import '/features/users/di/users.providers.dart';
import '/shared/states/pagination.state.dart';
import '../../../../shared/widgets/feedbacks/widgets/app_file_viewer.dart';
import '../../../../shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/misc/app_chip.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '../models/user.filter_chips.dart';

class UsersManagementScreen extends ConsumerStatefulWidget {
  /// Base route of the users section (redirects to [defaultLocation]).
  static const route = '/users';

  /// Status lists available per role, in display order. Drives the router,
  /// so adding a status here adds its route.
  static const Map<UserRoleType, List<UserStatus>> listsByRole = {
    UserRoleType.customer: [UserStatus.active, UserStatus.blocked],
    UserRoleType.guard: [
      UserStatus.approvalPending,
      UserStatus.active,
      UserStatus.rejected,
      UserStatus.blocked,
    ],
    UserRoleType.company: [
      UserStatus.approvalPending,
      UserStatus.active,
      UserStatus.rejected,
      UserStatus.blocked,
    ],
  };

  /// Status opened when only a role (or nothing) is in the URL.
  static const defaultStatus = UserStatus.active;

  /// `/users/<role>`, e.g. `/users/bodyguard`.
  static String roleLocation(UserRoleType role) => '$route/${role.slug}';

  /// `/users/<role>/<status>`, e.g. `/users/bodyguard/pending`.
  static String location(UserRoleType role, UserStatus status) =>
      '${roleLocation(role)}/${status.slug}';

  /// `/users/<role>/featured`, e.g. `/users/bodyguard/featured`.
  static String featuredLocation(UserRoleType role) =>
      '${roleLocation(role)}/featured';

  /// `/users/<role>/expired-requests`, e.g. `/users/bodyguard/expired-requests`.
  static String expiredRequestsLocation(UserRoleType role) =>
      '${roleLocation(role)}/expired-requests';

  static String get defaultLocation => roleLocation(UserRoleType.customer);

  const UsersManagementScreen({
    super.key,
    required this.role,
    this.status,
    this.featuredOnly = false,
    this.expiredRequestsOnly = false,
  });

  final UserRoleType role;
  final UserStatus? status;
  final bool featuredOnly;
  final bool expiredRequestsOnly;

  @override
  ConsumerState<UsersManagementScreen> createState() =>
      _UsersManagementScreenState();
}

class _UsersManagementScreenState extends ConsumerState<UsersManagementScreen> {
  late final TextEditingController _searchController;
  late final ValueNotifier<UserChipFilter> _filterNotifier;

  UsersListKey get _listKey {
    final filter = _filterNotifier.value;
    return (
      role: widget.role,
      status: widget.expiredRequestsOnly ? null : filter.status,
      featuredOnly: !widget.expiredRequestsOnly && filter.featuredOnly,
      expiredRequestsOnly: widget.expiredRequestsOnly,
    );
  }

  ProviderListenable<AsyncValue<PaginationState<UserModel>>> get provider =>
      usersControllerProvider(_listKey);
  UsersController get controller =>
      ref.read(usersControllerProvider(_listKey).notifier);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _filterNotifier = ValueNotifier<UserChipFilter>((
      status: widget.status,
      featuredOnly: widget.featuredOnly,
    ));
  }

  @override
  void didUpdateWidget(covariant UsersManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.role != widget.role ||
        oldWidget.status != widget.status ||
        oldWidget.featuredOnly != widget.featuredOnly ||
        oldWidget.expiredRequestsOnly != widget.expiredRequestsOnly) {
      _filterNotifier.value = (
        status: widget.status,
        featuredOnly: widget.featuredOnly,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _filterNotifier.dispose();
    super.dispose();
  }

  // Approve / reject moved to the user details screen, where each document
  // is reviewed on its own and a reason is required for every rejection
  // (UserReviewController, documentation/user_review_and_rejection.md).
  // Future<void> _onVerifyUser(UserModel item) async {

  //   await controller.markVerified(item.id);
  //   if (mounted) {
  //     ref
  //         .read(provider)
  //         .handleResult(
  //           successMessage: '${item.name} has been approved successfully',
  //           fallbackErrorMessage: 'Failed to approve user',
  //         );
  //   }
  // }

  // Future<void> _onRejectUser(UserModel item) async {

  //   final result = await AppPopup.showRejectConfirmation(
  //     context,
  //     itemName: item.name,
  //   );

  //   if (result?.action == PopupAction.confirm && mounted) {
  //     await controller.rejectUser(item.id);

  //     if (mounted) {
  //       ref
  //           .read(provider)
  //           .handleResult(
  //             successMessage: '${item.name} has been rejected',
  //             fallbackErrorMessage: 'Failed to reject user',
  //           );
  //     }
  //   }
  // }

  Future<void> _onViewUser(UserModel item) async {
    UserDetailsScreen.showAsSidebar(context: context, userId: item.id);
  }

  Future<void> _onToggleBlock(UserModel item, bool block) async {
    final itemName = item.name.isNotEmpty
        ? item.name
        : (item.company?.companyName ?? item.email);
    final result = block
        ? await AppPopup.showBlockConfirmation(context, itemName: itemName)
        : await AppPopup.showUnblockConfirmation(context, itemName: itemName);

    if (result?.action == PopupAction.confirm && mounted) {
      await controller.toggleBlock(item.id, block);

      if (mounted) {
        ref
            .read(provider)
            .handleResult(
              successMessage: block
                  ? '$itemName has been blocked'
                  : '$itemName has been unblocked',
              fallbackErrorMessage: 'Failed to update user status',
            );
      }
    }
  }

  Future<void> _onDeleteUser(UserModel item) async {
    final itemName = item.name.isNotEmpty
        ? item.name
        : (item.company?.companyName ?? item.email);
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: itemName,
    );

    if (result?.action == PopupAction.confirm && mounted) {
      await controller.deleteRecord(item.id);

      if (mounted) {
        ref
            .read(provider)
            .handleResult(
              successMessage: 'User deleted successfully',
              fallbackErrorMessage: 'Failed to delete user',
            );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ValueListenableBuilder<UserChipFilter>(
      valueListenable: _filterNotifier,
      builder: (context, activeFilter, _) => Consumer(
        // ref.watch and ref.listen need a build of their own: this builder
        // also runs when only the filter changes.
        builder: (context, ref, _) {
          final currentKey = (
            role: widget.role,
            status: widget.expiredRequestsOnly ? null : activeFilter.status,
            featuredOnly:
                !widget.expiredRequestsOnly && activeFilter.featuredOnly,
            expiredRequestsOnly: widget.expiredRequestsOnly,
          );
          final currentProvider = usersControllerProvider(currentKey);
          final currentController = ref.read(currentProvider.notifier);
          final canUpdate = ref.can(
            PermissionResource.users,
            PermissionAction.update,
          );
          final canDelete = ref.can(
            PermissionResource.users,
            PermissionAction.delete,
          );
          final asyncState = ref.watch(currentProvider);
          final paginationState =
              asyncState.value ?? const PaginationState<UserModel>();

          ref.listen(currentProvider, (previous, next) {
            next.showErrorSnackbar(
              fallbackErrorMessage: 'Failed to load Users',
            );
          });

          final columns = <TableColumn<UserModel>>[
            TableColumn<UserModel>(
              title: '#',
              width: AppSpacing.xxxl + AppSpacing.lg,
              alignment: Alignment.center,
              cellBuilder: (item, index) {
                return Text(
                  (paginationState.pageSize * (paginationState.page - 1) +
                          index +
                          1)
                      .toString(),
                  style: context.textTheme.bodyMedium
                      ?.decreaseSize(1)
                      .medium()
                      .colour(colors.onSurfaceSecondary),
                  textAlign: TextAlign.center,
                );
              },
            ),
            TableColumn<UserModel>(
              title: 'Profile',
              width: AppSpacing.xxxl * 2 + AppSpacing.md,
              alignment: Alignment.center,
              cellBuilder: (item, index) {
                return AppImage.network(
                  key: ValueKey(
                    '${item.id}_${item.profileImageUrl}_${item.updatedAt}',
                  ),
                  imageUrl: item.profileImageUrl,
                  width: 48,
                  height: 48,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  fit: BoxFit.cover,
                  onTap:
                      item.profileImageUrl != null &&
                          item.profileImageUrl!.isNotEmpty
                      ? () {
                          final photoTitle = item.name.isNotEmpty
                              ? item.name
                              : (item.company?.companyName ?? item.email);
                          AppFileViewer.show(
                            context: context,
                            title: '$photoTitle — Profile Photo',
                            fileUrl: item.profileImageUrl,
                          );
                        }
                      : null,
                  errorWidget: QuickContainer(
                    w: 48,
                    h: 48,
                    radius: AppRadius.full,
                    color: widget.role.color(context).withValues(alpha: 0.12),
                    alignment: Alignment.center,
                    child: Icon(
                      widget.role.icon,
                      size: 20,
                      color: widget.role.color(context),
                    ),
                  ),
                );
              },
            ),
            TableColumn<UserModel>(
              title: 'User Details',
              alignment: Alignment.centerLeft,
              cellBuilder: (item, index) {
                final displayName = item.name.isNotEmpty
                    ? item.name
                    : (item.company?.companyName ?? item.email);
                final isFeatured =
                    (item.role.isGuard && item.bodyguard?.isFeatured == true) ||
                    (item.role.isCompany && item.company?.isFeatured == true);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      style: context.textTheme.bodyMedium
                          ?.decreaseSize(1)
                          .semiBold(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (isFeatured) ...[
                      (AppSpacing.xs / 2).h,
                      AppChip(
                        color: colors.primary,
                        title: 'Featured',
                        icon: Icons.star_rounded,
                        size: AppChipSize.small,
                      ),
                    ],
                  ],
                );
              },
            ),
            TableColumn<UserModel>(
              title: 'Email',
              width: AppSpacing.xxxl * 9,
              alignment: Alignment.centerLeft,
              cellBuilder: (item, index) {
                final hasEmail = item.email.trim().isNotEmpty;
                return Text(
                  hasEmail ? item.email : '—',
                  style: context.textTheme.bodyMedium
                      ?.decreaseSize(1)
                      .semiBold()
                      .colour(
                        hasEmail ? colors.onSurface : colors.onSurfaceSecondary,
                      ),
                  maxLines: 1,
                  // overflow: TextOverflow.ellipsis,
                );
              },
            ),
            TableColumn<UserModel>(
              title: 'Phone Number',
              alignment: Alignment.centerLeft,
              cellBuilder: (item, index) {
                final phone = (item.phoneNumber ?? '').toE164(
                  countryCode: item.phoneCode,
                );
                return Text(
                  phone.isNotEmpty ? phone : '—',
                  style: context.textTheme.bodyMedium
                      ?.decreaseSize(1)
                      .semiBold(),
                  maxLines: 1,
                );
              },
            ),
            TableColumn<UserModel>(
              title: 'Status',
              width: AppSpacing.xxxl * 4,
              alignment: Alignment.center,
              cellBuilder: (item, index) {
                return AppChip(
                  color: item.status.color(context),
                  title: item.status.label(context.l10n),
                  icon: item.status.icon,
                  size: AppChipSize.small,
                );
              },
            ),
            TableColumn<UserModel>(
              title: 'Actions',
              width: AppSpacing.xxxl * 5,
              alignment: Alignment.center,
              cellBuilder: (item, index) {
                final isPending = item.status.isPendingApproval;
                final isVerified = item.status.isApproved;
                final isBlocked = item.status.isBlocked;

                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (isPending) ...[
                      // Approve / reject live on the user details screen.
                      // // Verify button
                      // Tooltip(
                      // message: 'Verify User',
                      // child: InkWell(
                      // onTap: () => _onVerifyUser(item),
                      // borderRadius: AppRadius.smRadius,
                      // child: QuickContainer(
                      // p: AppSpacing.xs + 2,
                      // radius: AppRadius.sm,
                      // color: colors.success.withValues(alpha: 0.1),
                      // border: Border.all(
                      // color: colors.success.withValues(alpha: 0.3),
                      // ),
                      // child: Icon(
                      // Icons.check_circle_outline_rounded,
                      // size: AppSpacing.lg,
                      // color: colors.success,
                      // ),
                      // ),
                      // ),
                      // ),
                      // AppSpacing.sm.w,
                      // // Reject button (deletes user)
                      // Tooltip(
                      // message: 'Reject & Delete User',
                      // child: InkWell(
                      // onTap: () => _onRejectUser(item),
                      // borderRadius: AppRadius.smRadius,
                      // child: QuickContainer(
                      // p: AppSpacing.xs + 2,
                      // radius: AppRadius.sm,
                      // color: colors.error.withValues(alpha: 0.1),
                      // border: Border.all(
                      // color: colors.error.withValues(alpha: 0.3),
                      // ),
                      // child: Icon(
                      // Icons.cancel_outlined,
                      // size: AppSpacing.lg,
                      // color: colors.error,
                      // ),
                      // ),
                      // ),
                      // ),
                    ] else if (isVerified) ...[
                      // Block button
                      if (canUpdate) ...[
                        AppButton.outline(
                          icon: Icons.block_outlined,
                          tooltip: 'Block User',
                          type: .warning,
                          onPressed: () => _onToggleBlock(item, true),
                          size: .small,
                        ),
                        AppSpacing.sm.w,
                      ],
                      // Delete button
                      if (canDelete)
                        AppButton.outline(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Delete User',
                          type: .danger,
                          onPressed: () => _onDeleteUser(item),
                          size: .small,
                        ),
                    ] else if (isBlocked) ...[
                      // Unblock button
                      if (canUpdate) ...[
                        AppButton.outline(
                          icon: Icons.lock_open_rounded,
                          tooltip: 'Unblock User',
                          type: .success,
                          onPressed: () => _onToggleBlock(item, false),
                          size: .small,
                        ),
                        AppSpacing.sm.w,
                      ],
                      // Delete button
                      if (canDelete)
                        AppButton.outline(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Delete User',
                          type: .danger,
                          onPressed: () => _onDeleteUser(item),
                          size: .small,
                        ),
                    ] else ...[
                      // Other states: delete only. Approval happens on the details screen.
                      if (canDelete)
                        AppButton.outline(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Delete User',
                          type: .danger,
                          onPressed: () => _onDeleteUser(item),
                          size: .small,
                        ),
                    ],

                    AppSpacing.sm.w,
                    AppButton.outline(
                      icon: Icons.remove_red_eye,
                      tooltip: 'Details',
                      type: .primary,
                      onPressed: () => _onViewUser(item),
                      size: .small,
                    ),
                  ],
                );
              },
            ),
          ];

          final roleLabel = widget.role.label(context.l10n);
          final filterChips = widget.expiredRequestsOnly
              ? const <TableFilterChip>[]
              : UserFilterChips.list(
                  statuses:
                      UsersManagementScreen.listsByRole[widget.role] ??
                      const [],
                  featured:
                      widget.role == UserRoleType.guard ||
                      widget.role == UserRoleType.company,
                );

          return AdminPageBody(
            child: AdminTableBuilder<UserModel>(
              title: widget.expiredRequestsOnly
                  ? '$roleLabel Expired Requests'
                  : '$roleLabel Management',
              subtitle: widget.expiredRequestsOnly
                  ? 'Active $roleLabel accounts with resubmitted or resubmit-rejected documents'
                  : 'Manage $roleLabel accounts, verification statuses, and credentials',
              columns: columns,
              rowHeight: AppSpacing.xxxl * 2,
              tableData: paginationState.items,
              searchController: _searchController,
              showSearchField: true,
              currentPage: paginationState.page,
              totalEntries: paginationState.total,
              rowsPerPage: paginationState.pageSize,
              load: asyncState.isLoading,
              onRowTap: _onViewUser,
              activeFilter: widget.expiredRequestsOnly ? null : activeFilter,
              filterChips: filterChips,
              maxVisibleChips: 6,
              onFilterChanged: (filter) {
                if (filter case final UserChipFilter next) {
                  _filterNotifier.value = next;
                  ref
                      .read(
                        usersControllerProvider((
                          role: widget.role,
                          status: next.status,
                          featuredOnly: next.featuredOnly,
                          expiredRequestsOnly: false,
                        )).notifier,
                      )
                      .getPaginatedRecords(
                        forceRefresh: true,
                        search: _searchController.text,
                      );
                  return;
                }
                currentController.getPaginatedRecords(
                  forceRefresh: true,
                  search: _searchController.text,
                );
              },
              onSearch: (query) {
                currentController.getPaginatedRecords(
                  forceRefresh: true,
                  search: query?.toString(),
                );
              },
              onRefresh: () async {
                await currentController.getPaginatedRecords(forceRefresh: true);
              },
              onPrevious: () async {
                await currentController.getPaginatedRecords(
                  page: paginationState.page - 1,
                );
              },
              onLoadMore: () async {
                await currentController.getPaginatedRecords(
                  page: paginationState.page + 1,
                );
              },
              onPageSelected: (page) async {
                await currentController.getPaginatedRecords(page: page);
              },
              onLimitChange: (limit) {
                currentController.getPaginatedRecords(
                  forceRefresh: true,
                  pageSize: limit,
                );
              },
            ),
          );
        },
      ),
    );
  }
}
