import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/core/di/injection_container.dart';
import 'package:guardup/features/auth/auth.dart';
import 'package:guardup/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import 'package:guardup/shared/widgets/sections/wrapper_card.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '/features/body_guard/presentation/screens/body_guard_complete_profile.screen.dart';
import '/features/body_guard/presentation/screens/body_guard_upload_documents.screen.dart';
import '/features/body_guard/presentation/screens/company_bodyguards.screen.dart';
import '/features/company/presentation/screens/company_complete_profile.screen.dart';
import '/features/legal/presentation/screens/contact_us.screen.dart';
import '/features/customer/presentation/screens/customer_home.screen.dart';
import '/features/company/presentation/screens/company_upload_documents.screen.dart';

/// Route arguments for [AdminApprovalScreen] in the company-managed bodyguard flow.
final class AdminApprovalArgs {
  const AdminApprovalArgs({
    this.bodyguard,
    this.isCompanyBodyguardFlow = false,
  });

  final BodyGuardModel? bodyguard;
  final bool isCompanyBodyguardFlow;
}

/// Screen displaying the application status / review stage for onboarding operatives & companies,
/// or for company-managed bodyguards submitted for admin verification.
class AdminApprovalScreen extends StatelessWidget {
  static const route = '/admin-approval';

  final BodyGuardModel? bodyguard;
  final bool isCompanyBodyguardFlow;

  const AdminApprovalScreen({
    super.key,
    this.bodyguard,
    this.isCompanyBodyguardFlow = false,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<AccountBloc>(),
      child: _AdminApprovalView(
        bodyguard: bodyguard,
        isCompanyBodyguardFlow: isCompanyBodyguardFlow,
      ),
    );
  }
}

class _AdminApprovalView extends StatefulWidget {
  final BodyGuardModel? bodyguard;
  final bool isCompanyBodyguardFlow;

  const _AdminApprovalView({
    this.bodyguard,
    this.isCompanyBodyguardFlow = false,
  });

  @override
  State<_AdminApprovalView> createState() => _AdminApprovalViewState();
}

class _AdminApprovalViewState extends State<_AdminApprovalView> {
  void _navigateToListing(BuildContext context) {
    context.go(CompanyBodyguardsScreen.route);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.isCompanyBodyguardFlow) {
        context.read<AuthBloc>().add(const AuthProfileRefreshRequested());
      }
    });
  }

  String _buildRejectionMessage(AuthState state) {
    final profileReason = state.profileRejectionReason;
    final hasDocRejection = state.hasRejectedDocuments;

    if (profileReason != null && hasDocRejection) {
      return 'Application Needs Revision:\n• Profile: $profileReason\n• Documents: One or more documents were rejected. Please review feedback and re-upload.';
    } else if (profileReason != null) {
      return 'Profile Revision Required:\n$profileReason\n\nPlease tap "Edit Profile Details" below to correct your information.';
    } else if (hasDocRejection) {
      return 'Document Revision Required:\nOne or more documents did not meet our verification standards. Please tap "Review & Re-upload Documents" below to re-upload.';
    }
    return context.l10n.yourApplicationWasRejectedPleaseReview;
  }

  void _checkStatus() {
    if (context.read<AccountBloc>().state.status.isLoading) return;
    context.read<AccountBloc>().add(const AccountProfileRefreshed());
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final isChecking = context.watch<AccountBloc>().state.status.isLoading;
    final isRejected = !widget.isCompanyBodyguardFlow && authState.isRejected;
    final statusColor = isRejected
        ? context.colors.error
        : context.colors.primary;

    return BlocListener<AccountBloc, AccountState>(
      listenWhen: (prev, curr) => prev.status != curr.status,
      listener: (context, accountState) {
        if (accountState.status.isFailure) {
          AppSnackbar.error(
            context.apiErrorText(
              accountState.status.errorOrNull,
              fallback: context.l10n.failedToCheckStatusPleaseCheck,
            ),
          );
          return;
        }
        if (accountState.status.isSuccess &&
            accountState.status.dataOrNull == AccountAction.profileRefreshed) {
          final profile = accountState.updatedUser;
          if (profile == null) {
            AppSnackbar.info(context.l10n.yourApplicationIsStillUnderReview);
            return;
          }
          final effectiveStatus = profile.role == UserRole.customer
              ? UserStatus.active
              : profile.status;
          if (effectiveStatus == UserStatus.active) {
            AppSnackbar.success(context.l10n.yourProfileHasBeenApprovedWelcome);
            context.go(CustomerHomeScreen.route);
          } else if (effectiveStatus == UserStatus.rejected) {
            final reason = profile.rejectionReason;
            AppSnackbar.error(
              reason != null && reason.isNotEmpty
                  ? 'Application Rejected: $reason'
                  : context.l10n.yourApplicationWasRejectedPleaseReview,
            );
          } else if (effectiveStatus == UserStatus.blocked) {
            AppSnackbar.error(context.l10n.yourAccountHasBeenSuspended);
          } else {
            AppSnackbar.info(context.l10n.yourApplicationIsUnderReviewBy);
          }
        }
      },
      child: PopScope(
        canPop: !widget.isCompanyBodyguardFlow,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (widget.isCompanyBodyguardFlow) {
            _navigateToListing(context);
          }
        },
        child: Scaffold(
          appBar: AppAppBar.transparent(
            titleWidget: Assets.svg.appBanner.svg(height: AppSizes.iconLg),
            alignTitle: .center,
            showBackIcon: widget.isCompanyBodyguardFlow,
            onBackTap: widget.isCompanyBodyguardFlow
                ? () => _navigateToListing(context)
                : null,
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: context.horizontalEdgeInsets,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          AppSpacing.md.h,

                          // Main Application Status Card (NO GLOW, clean border)
                          WrapperCard(
                            borderColor: isRejected
                                ? context.colors.error.withValues(alpha: 0.4)
                                : null,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AppSpacing.sm.h,
                                // 1. Top Bar: APPLICATION STATUS + Step 2 of 3 Pill
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        QuickContainer(
                                          w: 10,
                                          h: 10,
                                          radius: AppRadius.full,
                                          color: statusColor,
                                        ),
                                        AppSpacing.sm.w,
                                        Text(
                                          isRejected
                                              ? 'APPLICATION REJECTED'
                                              : (widget.isCompanyBodyguardFlow
                                                    ? 'APPLICATION SUBMITTED'
                                                    : context
                                                          .l10n
                                                          .applicationStatus),
                                          style: context.textTheme.labelMedium
                                              ?.bold()
                                              .colour(statusColor)
                                              .textSpacing(1.2),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                AppSpacing.xl.h,

                                // Thin Divider below header row
                                Container(
                                  height: 1,
                                  color: context.colors.outline.withValues(
                                    alpha: 0.15,
                                  ),
                                ),
                                AppSpacing.xxl.h,

                                // 2. Application Submitted Title
                                Text(
                                  isRejected
                                      ? context.l10n.applicationNeedsRevision
                                      : (widget.isCompanyBodyguardFlow
                                            ? context
                                                  .l10n
                                                  .bodyguardApplicationSubmitted
                                            : context
                                                  .l10n
                                                  .applicationSubmitted),
                                  textAlign: TextAlign.center,
                                  style: context.textTheme.titleMedium?.bold(),
                                ),
                                AppSpacing.xxl.h,

                                // 3. Horizontal 3-Step Stepper
                                _buildStepper(context, isRejected: isRejected),
                                AppSpacing.xxxl.h,

                                // 4. Under Review or Rejection Info Box
                                WrapperCard(
                                  backgroundColor: isRejected
                                      ? context.colors.error.withValues(
                                          alpha: 0.08,
                                        )
                                      : context.colors.surfaceDim,
                                  borderColor: isRejected
                                      ? context.colors.error.withValues(
                                          alpha: 0.3,
                                        )
                                      : null,
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      QuickContainer(
                                        w: 32,
                                        h: 32,
                                        radius: AppRadius.md,
                                        color: statusColor.withValues(
                                          alpha: 0.2,
                                        ),
                                        border: Border.all(
                                          color: statusColor.withValues(
                                            alpha: 0.4,
                                          ),
                                          width: 1,
                                        ),
                                        alignment: Alignment.center,
                                        child: isRejected
                                            ? Icon(
                                                Icons.error_outline_rounded,
                                                size: AppSizes.iconSm,
                                                color: context.colors.error,
                                              )
                                            : Assets.svg.clock.svg(
                                                width: AppSizes.iconXs,
                                                height: AppSizes.iconXs,
                                              ),
                                      ),
                                      AppSpacing.md.w,
                                      Expanded(
                                        child: Text(
                                          widget.isCompanyBodyguardFlow
                                              ? 'Your bodyguard\'s profile and documents have been submitted to admin for verification. Once approved, the bodyguard will be active and available in your company roster.'
                                              : (isRejected
                                                    ? _buildRejectionMessage(
                                                        authState,
                                                      )
                                                    : context
                                                          .l10n
                                                          .applicationUnderReviewNotice),
                                          style: context.textTheme.bodySmall
                                              ?.colour(
                                                isRejected
                                                    ? context.colors.error
                                                    : context
                                                          .colors
                                                          .onSurfaceVariant,
                                              )
                                              .lineHeight(1.45),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          AppSpacing.colossal.h,

                          // 5. Actions (Check Status, Back to Home, & Logout)
                          if (widget.isCompanyBodyguardFlow) ...[
                            AppButton(
                              text: context.l10n.okayBackToGuardList,
                              leading: const Icon(
                                Icons.people_outline_rounded,
                                size: AppSizes.iconSmd,
                              ),
                              onPressed: () => _navigateToListing(context),
                            ),
                          ] else if (authState.isApproved) ...[
                            AppButton(
                              text: context.l10n.goToHome,
                              trailing: const Icon(
                                Icons.arrow_forward_rounded,
                                size: AppSizes.iconSmd,
                              ),
                              onPressed: () {
                                context.go(CustomerHomeScreen.route);
                              },
                            ),
                          ] else if (isRejected) ...[
                            if (authState.hasRejectedDocuments) ...[
                              AppButton(
                                text: context.l10n.reviewReUploadDocuments,
                                trailing: const Icon(
                                  Icons.upload_file_rounded,
                                  size: AppSizes.iconSmd,
                                ),
                                onPressed: () {
                                  if (authState.isGuard) {
                                    context.push(
                                      BodyGuardUploadDocumentsScreen.route,
                                    );
                                  } else {
                                    context.push(UploadDocumentsScreen.route);
                                  }
                                },
                              ),
                              AppSpacing.md.h,
                            ],
                            AppButton(
                              type: authState.hasRejectedDocuments
                                  ? ButtonType.secondaryOff
                                  : ButtonType.primary,
                              text: context.l10n.editProfileDetails,
                              trailing: const Icon(
                                Icons.edit_outlined,
                                size: AppSizes.iconSmd,
                              ),
                              onPressed: () {
                                if (authState.isGuard) {
                                  context.push(
                                    BodyGuardCompleteProfileScreen.route,
                                  );
                                } else {
                                  context.push(
                                    CompanyCompleteProfileScreen.route,
                                  );
                                }
                              },
                            ),
                            AppSpacing.md.h,
                            AppButton(
                              type: ButtonType.secondaryOff,
                              text: context.l10n.checkStatus,
                              leading: isChecking
                                  ? const SizedBox(
                                      width: AppSizes.iconSmd,
                                      height: AppSizes.iconSmd,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Colors.black,
                                            ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.refresh_rounded,
                                      size: AppSizes.iconSmd,
                                    ),
                              onPressed: isChecking ? null : _checkStatus,
                            ),
                            AppSpacing.md.h,
                            AppButton(
                              type: ButtonType.text,
                              text: context.l10n.contactUs,
                              leading: Icon(
                                Icons.support_agent_rounded,
                                size: AppSizes.iconSmd,
                                color: context.colors.primary,
                              ),
                              onPressed: () =>
                                  context.push(ContactUsScreen.route),
                            ),
                            AppSpacing.md.h,
                            AppButton(
                              type: ButtonType.text,
                              text: context.l10n.logoutButton,
                              leading: Icon(
                                Icons.logout_rounded,
                                size: AppSizes.iconSmd,
                                color: context.colors.onSurfaceVariant,
                              ),
                              onPressed: () {
                                context.read<AuthBloc>().add(
                                  const AuthSignOutRequested(),
                                );
                                context.go(LoginScreen.route);
                              },
                            ),
                            AppSpacing.sm.h,
                          ] else ...[
                            AppButton(
                              text: context.l10n.checkStatus,
                              leading: isChecking
                                  ? const SizedBox(
                                      width: AppSizes.iconSmd,
                                      height: AppSizes.iconSmd,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                              Colors.black,
                                            ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.refresh_rounded,
                                      size: AppSizes.iconSmd,
                                    ),
                              onPressed: isChecking ? null : _checkStatus,
                            ),
                            AppSpacing.md.h,

                            AppButton(
                              type: ButtonType.text,
                              text: context.l10n.logoutButton,
                              leading: Icon(
                                Icons.logout_rounded,
                                size: AppSizes.iconSmd,
                                color: context.colors.onSurfaceVariant,
                              ),
                              onPressed: () {
                                context.read<AuthBloc>().add(
                                  const AuthSignOutRequested(),
                                );
                                context.go(LoginScreen.route);
                              },
                            ),
                            AppSpacing.sm.h,
                          ],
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
      ),
    );
  }

  Widget _buildStepper(BuildContext context, {bool isRejected = false}) {
    const circleSize = 36.0;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Column(
        children: [
          // Row of Circles and Connecting Lines
          Row(
            children: [
              // Step 1: Documents (Completed)
              QuickContainer(
                w: circleSize,
                h: circleSize,
                radius: AppRadius.full,
                color: context.colors.primary,
                alignment: Alignment.center,
                child: Icon(
                  Icons.check,
                  size: AppSizes.iconMd,
                  color: context.colors.onPrimary,
                ),
              ),

              // Connecting Line 1-2
              Expanded(
                child: Container(
                  height: 2,
                  color: isRejected
                      ? context.colors.error.withValues(alpha: 0.5)
                      : context.colors.primary,
                ),
              ),

              // Step 2: Review (Current Active / Rejected)
              QuickContainer(
                w: circleSize,
                h: circleSize,
                radius: AppRadius.full,
                color: context.colors.surfaceDim,
                border: Border.all(
                  color: isRejected
                      ? context.colors.error
                      : context.colors.primary,
                  width: 2,
                ),
                alignment: Alignment.center,
                child: isRejected
                    ? Icon(
                        Icons.close_rounded,
                        size: AppSizes.iconSm,
                        color: context.colors.error,
                      )
                    : QuickContainer(
                        w: 8,
                        h: 8,
                        radius: AppRadius.full,
                        color: context.colors.primary,
                      ),
              ),

              // Connecting Line 2-3 (Inactive Outline)
              Expanded(
                child: Container(
                  height: 2,
                  color: context.colors.outline.withValues(alpha: 0.25),
                ),
              ),

              // Step 3: Approval (Upcoming Locked)
              QuickContainer(
                w: circleSize,
                h: circleSize,
                radius: AppRadius.full,
                color: context.colors.surfaceDim,
                border: Border.all(
                  color: context.colors.outline.withValues(alpha: 0.45),
                  width: 2,
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.lock_rounded,
                  size: AppSizes.iconSm,
                  color: context.colors.onSurfaceVariant.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          AppSpacing.sm.h,

          // Row of Labels Aligned Below Circles
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(
                width: 72,
                child: Text(
                  context.l10n.documents,
                  textAlign: TextAlign.start,
                  style: context.textTheme.labelSmall?.colour(
                    context.colors.primary,
                  ),
                ),
              ),
              SizedBox(
                width: 72,
                child: Text(
                  isRejected ? 'Rejected' : context.l10n.review,
                  textAlign: TextAlign.center,
                  style: context.textTheme.labelSmall?.colour(
                    isRejected
                        ? context.colors.error
                        : context.colors.onSurface,
                  ),
                ),
              ),
              SizedBox(
                width: 72,
                child: Text(
                  context.l10n.approval,
                  textAlign: TextAlign.end,
                  style: context.textTheme.labelSmall?.colour(
                    context.colors.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
