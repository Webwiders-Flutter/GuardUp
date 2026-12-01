import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/features/auth/auth.dart';
import 'package:guardup/features/booking/booking.dart';
import 'package:guardup/features/company/company.dart';
import 'package:guardup/shared/widgets/buttons/app_button.dart';
import 'package:guardup/shared/widgets/feedbacks/widgets/app_file_preview.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/extensions/user_document.extension.dart';
import '/features/settings/settings.dart';
import '/gen/assets.gen.dart';
import '/shared/widgets/booking/booking_slot_draft.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/misc/skeleton_effect.dart';
import '/shared/widgets/navigation/app_tab_bar.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/document_expiry_banner.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../bloc/bodyguard_details/bodyguard_details_bloc.dart';
import '../../data/enums/bodyguard_availability_status.enum.dart';
import '../../data/models/body_guard.model.dart';
import '../widgets/guard_metrics_row.widget.dart';
import '../widgets/guard_profile_header.widget.dart';
import '../widgets/tabs/bodyguard_documents.widget.dart';
import '../widgets/tabs/company_guard_bookings_tab.widget.dart';
import '../widgets/tabs/company_guard_overview_tab.widget.dart';
import '../widgets/tabs/customer_guard_about_tab.widget.dart';
import '../widgets/tabs/customer_guard_experience_tab.widget.dart';
import '../widgets/tabs/customer_guard_reviews_tab.widget.dart';
import 'body_guard_complete_profile.screen.dart';
import 'body_guard_profile.screen.dart';
import '/features/body_guard/data/fixtures/bodyguard.fixtures.dart';
import '/core/extensions/localization.extension.dart';

/// Route arguments for [GuardDetailScreen]: the bodyguard id, plus an
/// optional [preview] shown while the details load.
final class GuardDetailsArgs {
  const GuardDetailsArgs({
    required this.bodyguardId,
    this.preview,
    this.isCompanyView,
  });

  GuardDetailsArgs.fromModel(BodyGuardModel bodyguard, {this.isCompanyView})
    : bodyguardId = bodyguard.id,
      preview = bodyguard;

  final String bodyguardId;
  final BodyGuardModel? preview;
  final bool? isCompanyView;
}

/// Consolidated, role-adaptive bodyguard detail screen.
///
/// Accepts a mandatory [id] and an optional [bodyguard] model.
/// If [bodyguard] is passed, displays it immediately while fetching full joined
/// details (company, documents, services, availabilities) in the background.
/// If only [id] is passed, fetches the full model via [BodyguardDetailsBloc].
///
/// Adapts dynamically for Company (Overview, Document, Booking + Edit CTA)
/// and Customer (About, Experience, Reviews + Sticky Book Now CTA).
class GuardDetailScreen extends StatelessWidget {
  static const route = '/guard-detail';
  static const int documentsTabIndex = 1;

  static String get documentsLocation => '$route?tab=$documentsTabIndex';

  final String id;
  final BodyGuardModel? bodyguard;
  final bool? isCompanyView;
  final int initialTabIndex;

  const GuardDetailScreen({
    super.key,
    required this.id,
    this.bodyguard,
    this.isCompanyView,
    this.initialTabIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    final targetId = id.isNotEmpty ? id : (bodyguard?.id ?? '');
    return BlocProvider(
      create: (_) =>
          sl<BodyguardDetailsBloc>(param1: targetId, param2: bodyguard)
            ..add(const BodyguardDetailsStarted()),
      child: _GuardDetailView(
        id: id,
        isCompanyView: isCompanyView,
        initialTabIndex: initialTabIndex,
      ),
    );
  }
}

class _GuardDetailView extends StatefulWidget {
  final String id;
  final bool? isCompanyView;
  final int initialTabIndex;

  const _GuardDetailView({
    required this.id,
    this.isCompanyView,
    this.initialTabIndex = 0,
  });

  @override
  State<_GuardDetailView> createState() => _GuardDetailViewState();
}

class _GuardDetailViewState extends State<_GuardDetailView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  static const List<String> _companyTabs = ['Overview', 'Document', 'Booking'];
  static const List<String> _customerTabs = ['About', 'Experience', 'Reviews'];

  // Booking slots for Customer view
  final ValueNotifier<List<BookingSlotDraft>> _slotsNotifier = ValueNotifier(
    [],
  );

  bool get _isCompany {
    if (widget.isCompanyView != null) return widget.isCompanyView!;
    return context.read<AuthBloc>().state.isCompany;
  }

  List<String> get _activeTabs => _isCompany ? _companyTabs : _customerTabs;

  /// Only customers save guards to "My Guards".
  bool get _canSave => !_isCompany && context.read<AuthBloc>().state.isCustomer;

  int get _durationHours =>
      _slotsNotifier.value.fold<int>(0, (sum, s) => sum + s.durationHours);

  double _hourlyRate(BodyGuardModel? guard) => guard?.hourlyRate ?? 0.0;
  double _totalAmount(BodyGuardModel? guard) =>
      _hourlyRate(guard) * _durationHours;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: _activeTabs.length,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, _activeTabs.length - 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    _slotsNotifier.dispose();
    super.dispose();
  }

  void _onBookNowPressed(BodyGuardModel? guard) {
    final slots = _slotsNotifier.value;
    final firstSlot = slots.isNotEmpty
        ? slots.first
        : BookingSlotDraft(
            date: DateTime.now(),
            startTime: const TimeOfDay(hour: 10, minute: 0),
            durationHours: 2,
          );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => GuardBookingScreen(
          bodyguard: guard,
          startDate: firstSlot.date,
          startTime: firstSlot.startTime,
          endDate: firstSlot.date,
          endTime: firstSlot.endTime,
          durationHours: _durationHours > 0 ? _durationHours : 2,
          hourlyRate: _hourlyRate(guard),
          initialSlots: slots,
        ),
      ),
    );
  }

  Future<void> _onEditPressed(BodyGuardModel? guard) async {
    if (guard == null) return;
    if (guard.verificationStatus == UserStatus.active) {
      await context.push(BodyGuardProfileScreen.route, extra: guard);
    } else {
      await context.push(BodyGuardCompleteProfileScreen.route, extra: guard);
    }
    if (mounted) {
      context.read<BodyguardDetailsBloc>().add(
        const BodyguardDetailsRefreshed(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<BodyguardDetailsBloc, BodyguardDetailsState>(
      listenWhen: (previous, current) =>
          previous.actionStatus != current.actionStatus,
      listener: (context, state) {
        if (state.actionStatus.isFailure) {
          AppSnackbar.error(
            context.apiErrorText(
              state.actionStatus.errorOrNull,
              fallback: state.actionStatus.errorMessageOrNull,
            ),
          );
        }
      },
      builder: (context, state) {
        final isSkeleton = state.isLoading && state.guard == null;
        final guard = isSkeleton ? bodyguardPlaceholders.first : state.guard;

        if (state.isFailure && state.guard == null) {
          return Scaffold(
            backgroundColor: context.colors.transparent,
            appBar: AppAppBar.transparent(
              title: context.l10n.guardDetails,
              showBackIcon: true,
              onBackTap: () => context.pop(),
            ),
            body: AppStateView.error(
              message: context.apiErrorText(
                state.status.errorOrNull,
                fallback: state.status.errorMessageOrNull,
              ),
              actionText: context.l10n.retry,
              onAction: () => context.read<BodyguardDetailsBloc>().add(
                const BodyguardDetailsRefreshed(),
              ),
            ),
          );
        }

        if (!isSkeleton && guard == null) {
          return Scaffold(
            backgroundColor: context.colors.transparent,
            appBar: AppAppBar.transparent(
              title: context.l10n.guardDetails,
              showBackIcon: true,
              onBackTap: () => context.pop(),
            ),
            body: AppStateView.empty(
              actionText: context.l10n.retry,
              onAction: () => context.read<BodyguardDetailsBloc>().add(
                const BodyguardDetailsRefreshed(),
              ),
            ),
          );
        }

        final guardName = guard?.name.isNotEmpty == true
            ? guard!.name
            : 'Vikram Singh';
        final photoPath =
            guard?.profileImageUrl ?? Assets.images.onboardingImage01.path;
        final isVerified = guard?.isVerified ?? true;
        final company = guard?.company;
        final hourlyRate = _hourlyRate(guard);

        return Skeletonizer(
          effect: SkeletonEffect.adaptiveShimmer(context),
          enabled: isSkeleton,
          child: Scaffold(
            backgroundColor: context.colors.transparent,
            appBar: AppAppBar.transparent(
              titleWidget: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      guardName,
                      style: context.textTheme.titleSmall?.bold().colour(
                        context.colors.onSurface,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (isVerified) ...[
                    AppSpacing.xs.w,
                    Assets.svg.verifiedShieldBadge.svg(width: 16, height: 16),
                  ],
                ],
              ),
              fontSize: 14,
              showBackIcon: true,
              alignTitle: AlignTitle.right,
              onBackTap: () => context.pop(),
            ),

            // Bottom Bar adapts by View Role
            bottomNavigationBar: _isCompany
                ? AppButton(
                    text: context.l10n.editGuard,
                    margin: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 18,
                    ),
                    onPressed: () => _onEditPressed(guard),
                  )
                : _buildCustomerBottomBar(guard),

            body: NestedScrollView(
              headerSliverBuilder: (context, innerBoxIsScrolled) {
                return [
                  SliverToBoxAdapter(
                    child: SingleChildScrollView(
                      padding: context.horizontalEdgeInsets,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppSpacing.sm.h,

                          // 1. Operative Hero Profile Card
                          GuardProfileHeaderWidget(
                            name: guardName,
                            specialization:
                                (guard?.qualifications?.isNotEmpty == true)
                                ? guard!.qualifications!
                                : (guard?.bio.isNotEmpty == true
                                      ? guard!.bio
                                      : context
                                            .l10n
                                            .licensedArmedCorporateVisits),
                            hourlyRate: hourlyRate,
                            imagePath: photoPath,
                            isVerified: isVerified,
                            isFeatured: guard?.isFeatured ?? false,
                            isSaved: guard?.isSaved ?? false,
                            onSaveToggle: _canSave && !isSkeleton
                                ? () => context
                                      .read<BodyguardDetailsBloc>()
                                      .add(const BodyguardDetailsSaveToggled())
                                : null,
                            onImageTap: () {
                              if (photoPath.isNotEmpty) {
                                AppFilePreviewSheet.show(
                                  context: context,
                                  title: guardName,
                                  fileUrl: photoPath,
                                );
                              }
                            },
                          ),
                          if (_isCompany && !isSkeleton)
                            Builder(
                              builder: (context) {
                                final remindDays = context
                                    .select<AdminSettingsCubit, int>(
                                      (c) => c.settings.remindExpiryBefore,
                                    );
                                final alert = (guard?.documents ?? const [])
                                    .expiryAlert(remindBeforeDays: remindDays);
                                if (alert.level ==
                                    DocumentExpiryAlertLevel.none) {
                                  return const SizedBox.shrink();
                                }
                                return DocumentExpiryBanner(
                                  alert: alert,
                                  padding: AppSpacing.md.tPadding,
                                  onTap: () => _tabController.animateTo(1),
                                );
                              },
                            ),

                          // 2. Affiliated Security Company Card (only if guard belongs to a company)
                          if (company != null) ...[
                            AppSpacing.md.h,
                            CompanyCard(
                              company: company,
                              onTap: _isCompany
                                  ? null
                                  : () {
                                      context.push(
                                        CompanyDetailsScreen.route,
                                        extra: company,
                                      );
                                    },
                              onBookNow: _isCompany
                                  ? null
                                  : () {
                                      context.push(
                                        CompanyBookingScreen.route,
                                        extra: company,
                                      );
                                    },
                            ),
                          ],

                          AppSpacing.md.h,

                          // 3. Three Metrics Summary Row
                          GuardMetricsRowWidget(
                            experience:
                                (guard?.experienceYears != null &&
                                    guard!.experienceYears > 0)
                                ? '${guard.experienceYears}+ yrs'
                                : '0 yrs',
                            qualifications:
                                (guard?.qualifications?.isNotEmpty == true)
                                ? guard!.qualifications!
                                : (guard?.bio.isNotEmpty == true
                                      ? guard!.bio
                                      : context.l10n.notSpecified),
                            status:
                                guard?.availabilityStatus ??
                                BodyguardAvailabilityStatus.notSet,
                            verificationStatus: guard?.verificationStatus,
                          ),

                          AppSpacing.md.h,
                        ],
                      ),
                    ),
                  ),
                ];
              },
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 4. Dynamic Underline Tab Bar
                  AppTabBar.underline(
                    controller: _tabController,
                    tabNames: _activeTabs,
                    isScrollable: false,
                    indicatorColor: context.colors.primary,
                    dividerColor: context.colors.outlineVariant,
                    height: 42,
                  ),
                  AppSpacing.md.h,

                  // 5. Dynamic Tab Content
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: _isCompany
                          ? _buildCompanyTabs(guard)
                          : _buildCustomerTabs(guard),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _buildCompanyTabs(BodyGuardModel? guard) {
    final currentGuard =
        guard ?? bodyguardPlaceholders.first.copyWith(id: widget.id);

    return [
      CompanyGuardOverviewTabWidget(bodyguard: currentGuard),
      SingleChildScrollView(
        padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
        child: BodyguardDocumentsWidget(
          bodyguard: currentGuard,
          onDocumentsUpdated: () => context.read<BodyguardDetailsBloc>().add(
            const BodyguardDetailsRefreshed(),
          ),
        ),
      ),
      CompanyGuardBookingsTabWidget(bodyguard: currentGuard),
    ];
  }

  List<Widget> _buildCustomerTabs(BodyGuardModel? guard) {
    final currentGuard =
        guard ?? bodyguardPlaceholders.first.copyWith(id: widget.id);

    return [
      CustomerGuardAboutTabWidget(bio: currentGuard.bio),
      CustomerGuardExperienceTabWidget(
        yearsExperience: currentGuard.experienceYears > 0
            ? '${currentGuard.experienceYears}+ Years'
            : '0 Years',

        services: (currentGuard.services?.isNotEmpty == true)
            ? currentGuard.services!.map((s) => s.name).toList()
            : currentGuard.serviceTypes
                  .map((s) => s.apiValue.replaceAll('_', ' '))
                  .toList(),
      ),
      CustomerGuardReviewsTabWidget(
        averageRating: currentGuard.rating,
        totalReviews: currentGuard.reviewCount,
        reviews: const [],
      ),
    ];
  }

  Widget _buildCustomerBottomBar(BodyGuardModel? guard) {
    return ValueListenableBuilder<List<BookingSlotDraft>>(
      valueListenable: _slotsNotifier,
      builder: (context, _, _) {
        return Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          decoration: BoxDecoration(
            color: context.colors.surface,
            border: Border(
              top: BorderSide(
                color: context.colors.outlineVariant.withValues(alpha: 0.6),
                width: 1,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.grandTotal,
                    style: context.textTheme.labelSmall
                        ?.copyWith(fontSize: 9.5, letterSpacing: 0.8)
                        .colour(context.colors.onSurfaceVariant),
                  ),
                  AppSpacing.xxs.h,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '\$${_totalAmount(guard).toStringAsFixed(2)}',
                        style: context.textTheme.titleLarge?.bold().colour(
                          context.colors.primary,
                        ),
                      ),
                      AppSpacing.xxs.w,
                      Text(
                        ' / $_durationHours hrs',
                        style: context.textTheme.bodySmall?.colour(
                          context.colors.onSurfaceVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              // Book Now CTA Button
              GestureDetector(
                onTap: () => _onBookNowPressed(guard),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    gradient: context.colors.primaryGradient,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: context.colors.primary.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        context.l10n.bookNowTitleCase,
                        style: context.textTheme.labelMedium?.colour(
                          context.colors.onPrimary,
                        ),
                      ),
                      AppSpacing.xs.w,
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 14,
                        color: context.colors.onPrimary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
