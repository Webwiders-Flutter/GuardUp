import 'promotion.form.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/enums/permission_action.enum.dart';
import '/core/enums/permission_resource.enum.dart';
import '/core/extensions/permission.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/promotion.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/features/users/presentation/screens/user_details.screen.dart';
import '/core/utils/banner_spec.dart';
import '/shared/states/pagination.state.dart';
import '/shared/widgets/admin_layout/admin_page_body.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/table/admin_table_builder.dart';
import '/shared/widgets/table/table_models.dart';
import '../../data/models/promotion.model.dart';
import '../../data/models/promotion_filters.model.dart';
import '../../di/promotion.providers.dart';
import '../controllers/promotion.controller.dart';
import '../widgets/promotion_status_chip.widget.dart';
import 'promotion_details.screen.dart';
import '../models/promotion.filter_chips.dart';

/// Admin listing of company ads, filtered by status or expiry.
///
/// When [companyFilter] is set (opened with "See Ads" from a company's
/// details) the table shows that company only, with a dismissible chip.
class PromotionsManagementScreen extends ConsumerStatefulWidget {
  static const route = '/promotions';

  /// Query parameters preselecting a filter chip.
  static const statusQueryParam = 'status';
  static const expiredQueryParam = 'expired';

  /// Location of the listing with [filter]'s chip selected.
  static String location(PromotionChipFilter filter) => Uri(
    path: route,
    queryParameters: {
      if (filter.status case final status?) statusQueryParam: status.apiValue,
      if (filter.expired) expiredQueryParam: '${filter.expired}',
    },
  ).toString();

  const PromotionsManagementScreen({
    super.key,
    this.companyFilter,
    this.initialFilter = PromotionFilterChips.all,
  });

  final PromotionCompanyFilter? companyFilter;
  final PromotionChipFilter initialFilter;

  @override
  ConsumerState<PromotionsManagementScreen> createState() =>
      _PromotionsManagementScreenState();
}

class _PromotionsManagementScreenState
    extends ConsumerState<PromotionsManagementScreen> {
  late final TextEditingController _searchController;
  late final ValueNotifier<PromotionListKey> _listKeyNotifier;

  PromotionController get _controller =>
      ref.read(promotionControllerProvider(_listKeyNotifier.value).notifier);

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _listKeyNotifier = ValueNotifier<PromotionListKey>((
      status: widget.initialFilter.status,
      expired: widget.initialFilter.expired,
      company: widget.companyFilter,
    ));
  }

  /// The shell keeps this screen alive: a new "See Ads" or dashboard navigation
  /// only changes the widget's filters.
  @override
  void didUpdateWidget(covariant PromotionsManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.companyFilter != widget.companyFilter ||
        oldWidget.initialFilter != widget.initialFilter) {
      _showList((
        status: widget.initialFilter.status,
        expired: widget.initialFilter.expired,
        company: widget.companyFilter,
      ));
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _listKeyNotifier.dispose();
    super.dispose();
  }

  /// Switches to the listing [key], reloading it with the current search.
  void _showList(PromotionListKey key) {
    _listKeyNotifier.value = key;
    ref
        .read(promotionControllerProvider(key).notifier)
        .getPaginatedRecords(
          forceRefresh: true,
          search: _searchController.text,
        );
  }

  void _openDetails(PromotionModel promotion) {
    PromotionDetailsScreen.show(context: context, promotionId: promotion.id);
  }

  Future<void> _openForm() async {
    final published = await PromotionFormScreen.showAsSidebar(
      context: context,
      company: _listKeyNotifier.value.company,
    );
    // Reloads with the current search.
    if (published == true && mounted) _showList(_listKeyNotifier.value);
  }

  List<TableColumn<PromotionModel>> _columns(
    PaginationState<PromotionModel> paginationState,
  ) {
    final colors = context.colors;
    final secondaryText = context.textTheme.bodySmall?.colour(
      colors.onSurfaceSecondary,
    );

    return [
      TableColumn<PromotionModel>(
        title: '#',
        width: AppSpacing.xxxl + AppSpacing.lg,
        alignment: Alignment.center,
        cellBuilder: (item, index) => Text(
          (paginationState.pageSize * (paginationState.page - 1) + index + 1)
              .toString(),
          style: secondaryText,
          textAlign: TextAlign.center,
        ),
      ),
      TableColumn<PromotionModel>(
        title: 'Advertisement',
        flex: 1,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Row(
          children: [
            if (item.bannerUrl case final bannerUrl?)
              AppImage.network(
                imageUrl: bannerUrl,
                width: AppSpacing.xxxl * 2,
                height: AppSpacing.xxxl * 2 / BannerSpec.aspectRatio,
                borderRadius: AppRadius.xsRadius,
              )
            else
              SizedBox(
                width: AppSpacing.xxxl * 2,
                height: AppSpacing.xxxl * 2 / BannerSpec.aspectRatio,
                child: Icon(
                  Icons.campaign_outlined,
                  color: context.colors.onSurfaceSecondary,
                ),
              ),
            AppSpacing.sm.w,
            Expanded(
              child: Text(
                item.title,
                style: context.textTheme.bodyMedium?.semiBold(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      TableColumn<PromotionModel>(
        title: 'Company',
        width: AppSpacing.xxxl * 5,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) {
          final userId = item.company?.userId;
          return Tooltip(
            message: 'View company details',
            child: InkWell(
              onTap: userId == null
                  ? null
                  : () => UserDetailsScreen.showAsSidebar(
                      context: context,
                      userId: userId,
                    ),
              child: Text(
                item.companyDisplayName,
                style: context.textTheme.bodyMedium?.semiBold().colour(
                  colors.primary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );
        },
      ),
      TableColumn<PromotionModel>(
        title: 'Runs',
        width: AppSpacing.xxxl * 6,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) =>
            Text(item.runDatesLabel, style: secondaryText),
      ),
      TableColumn<PromotionModel>(
        title: 'Fee',
        width: AppSpacing.xxxl * 2.5,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) => Text(
          item.amount.toUsdAmount,
          style: context.textTheme.bodyMedium?.bold().colour(colors.primary),
        ),
      ),
      TableColumn<PromotionModel>(
        title: 'Status',
        width: AppSpacing.xxxl * 4,
        alignment: Alignment.center,
        cellBuilder: (item, index) => PromotionStatusChip(promotion: item),
      ),
      TableColumn<PromotionModel>(
        title: 'Created Date',
        width: AppSpacing.xxxl * 4,
        alignment: Alignment.centerLeft,
        cellBuilder: (item, index) =>
            Text(item.createdAt?.postDate ?? '—', style: secondaryText),
      ),
      TableColumn<PromotionModel>(
        title: 'Actions',
        width: AppSpacing.xxxl * 4,
        alignment: Alignment.center,
        cellBuilder: (item, index) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppButton.outline(
              size: .small,
              type: .primary,
              tooltip: 'View Details',
              icon: Icons.visibility_outlined,
              onPressed: () => _openDetails(item),
            ),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = ref.can(
      PermissionResource.promotions,
      PermissionAction.create,
    );

    return ValueListenableBuilder<PromotionListKey>(
      valueListenable: _listKeyNotifier,
      builder: (context, listKey, _) {
        final asyncState = ref.watch(promotionControllerProvider(listKey));
        final paginationState =
            asyncState.value ?? const PaginationState<PromotionModel>();
        final company = listKey.company;
        void clearCompany() => _showList((
          status: listKey.status,
          expired: listKey.expired,
          company: null,
        ));

        return AdminPageBody(
          child: AdminTableBuilder<PromotionModel>(
            title: 'Advertisements Management',
            subtitle: 'Banner advertisements of security companies: schedule, fee and status.',
            columns: _columns(paginationState),
            tableData: paginationState.items,
            searchController: _searchController,
            showSearchField: true,
            currentPage: paginationState.page,
            totalEntries: paginationState.total,
            rowsPerPage: paginationState.pageSize,
            onRowTap: _openDetails,
            load: asyncState.isLoading,
            activeFilter: (status: listKey.status, expired: listKey.expired),
            filterChips: PromotionFilterChips.list(),
            activeFilters: [
              if (company != null)
                (
                  label: 'Company: ${company.name}',
                  icon: Icons.business_outlined,
                  key: 'company',
                  onRemove: clearCompany,
                ),
            ],
            onClearAllFilters: company != null ? clearCompany : null,
            onFilterChanged: (value) {
              final chip = value as PromotionChipFilter;
              _showList((
                status: chip.status,
                expired: chip.expired,
                company: company,
              ));
            },
            onSearch: (query) => _controller.getPaginatedRecords(
              forceRefresh: true,
              search: query?.toString(),
            ),
            onRefresh: () =>
                _controller.getPaginatedRecords(forceRefresh: true),
            onPrevious: () =>
                _controller.getPaginatedRecords(page: paginationState.page - 1),
            onLoadMore: () =>
                _controller.getPaginatedRecords(page: paginationState.page + 1),
            onPageSelected: (page) =>
                _controller.getPaginatedRecords(page: page),
            onLimitChange: (limit) => _controller.getPaginatedRecords(
              forceRefresh: true,
              pageSize: limit,
            ),
            actions: [
              if (canCreate)
                AppButton(
                  text: 'Add',
                  leading: Icon(
                    Icons.add_rounded,
                    size: AppSpacing.lg,
                    color: context.colors.onPrimary,
                  ),
                  size: ButtonSize.normal,
                  fullWidth: false,
                  onPressed: _openForm,
                ),
            ],
          ),
        );
      },
    );
  }
}
