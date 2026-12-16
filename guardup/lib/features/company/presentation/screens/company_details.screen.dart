import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:guardup/core/di/injection_container.dart';
import 'package:guardup/features/auth/auth.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/features/booking/booking.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/navigation/app_tab_bar.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '../../bloc/company_details/company_details_bloc.dart';
import '../../data/fixtures/company.fixtures.dart';
import '../../data/models/company.model.dart';
import '../widgets/company_card.dart';
import '../widgets/tabs/company_about_tab.dart';
import '../widgets/tabs/company_bodyguards_tab.dart';
import '/features/rating_and_reviews/rating_and_reviews.dart';
import '/core/extensions/localization.extension.dart';

/// Company operational profile and details screen.
///
/// Presents:
/// - Transparent [AppAppBar] with right-aligned "Company Profile" title
/// - Header [CompanyCard] with live presence and operative count
/// - Underline navigation [AppTabBar] switching between:
///   1. About (joined tenure, overview, and verified documents)
///   2. Bodyguards (deployed operative roster)
///   3. Reviews (client feedback and ratings)
class CompanyDetailsScreen extends StatelessWidget {
  static const route = '/company-details';

  final CompanyModel? company;
  final String? companyId;

  const CompanyDetailsScreen({super.key, this.company, this.companyId});

  @override
  Widget build(BuildContext context) {
    final effectiveId = companyId ?? company?.id ?? '';
    return BlocProvider(
      create: (_) =>
          sl<CompanyDetailsBloc>(param1: effectiveId, param2: company)
            ..add(const CompanyDetailsStarted()),
      child: _CompanyDetailsView(preview: company),
    );
  }
}

class _CompanyDetailsView extends StatefulWidget {
  final CompanyModel? preview;

  const _CompanyDetailsView({this.preview});

  @override
  State<_CompanyDetailsView> createState() => _CompanyDetailsViewState();
}

class _CompanyDetailsViewState extends State<_CompanyDetailsView>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CompanyDetailsBloc, CompanyDetailsState>(
      builder: (context, state) {
        final effectiveCompany =
            state.company ?? widget.preview ?? companyPlaceholders.first;
        final role = context.read<AuthBloc>().state.sessionRole;
        final showBookNow = role == UserRole.customer && state.company != null;

        return Scaffold(
          appBar: AppAppBar.transparent(
            title: context.l10n.companyProfile,
            showBackIcon: true,
          ),
          bottomNavigationBar: showBookNow
              ? SafeArea(
                  child: Padding(
                    padding:
                        context.horizontalEdgeInsets +
                        const EdgeInsets.only(
                          top: AppSpacing.sm,
                          bottom: AppSpacing.md,
                        ),
                    child: AppButton(
                      text: context.l10n.bookNowTitleCase,
                      type: ButtonType.primary,
                      trailing: Icon(
                        Icons.arrow_forward_rounded,
                        size: AppSizes.iconSm,
                        color: context.colors.onPrimary,
                      ),
                      onPressed: () => context.push(
                        CompanyGuardPickerScreen.route,
                        extra: CompanyGuardPickerArgs(
                          company: effectiveCompany,
                        ),
                      ),
                    ),
                  ),
                )
              : null,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // -------------------------------------------------------------
                // 1. Company Profile Header Card
                // -------------------------------------------------------------
                Padding(
                  padding: context.horizontalEdgeInsets,
                  child: CompanyCard(
                    company: effectiveCompany,
                    // onBookNow: () => _handleBookNow(effectiveCompany),
                  ),
                ),
                AppSpacing.md.h,

                // -------------------------------------------------------------
                // 2. Underline Tab Bar Navigation
                // -------------------------------------------------------------
                AppTabBar.underline(
                  controller: _tabController,
                  tabNames: [
                    'About',
                    'Bodyguards',
                    context.l10n.reviewsTabTitle(effectiveCompany.reviewCount),
                  ],
                  isScrollable: true,
                  padding: context.horizontalEdgeInsets,
                ),
                AppSpacing.md.h,

                // -------------------------------------------------------------
                // 3. Tab Content Views
                // -------------------------------------------------------------
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Tab 1: About, tenure, description, and verified documents
                      CompanyAboutTab(company: effectiveCompany),

                      // Tab 2: Company bodyguard operatives
                      CompanyBodyguardsTab(
                        companyId: effectiveCompany.id,
                        role: context.read<AuthBloc>().state.sessionRole,
                      ),

                      // Tab 3: Customer reviews and ratings
                      ReviewsTab(
                        filters: ReviewFilters(companyId: effectiveCompany.id),
                        rating: effectiveCompany.rating,
                        reviewCount: effectiveCompany.reviewCount,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
