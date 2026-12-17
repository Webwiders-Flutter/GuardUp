import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/extensions/number.extension.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/body_guard.dart';
import '/features/company/company.dart';
import '/features/customer/presentation/screens/bodyguards_list.screen.dart';
import '/features/services/services.dart';
import '/shared/models/geo_point.model.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '../widgets/service_area_search_field.widget.dart';
import '../widgets/sheets/company_picker_sheet.dart';
import '../widgets/sheets/services_picker_sheet.dart';

/// Route arguments for [SearchBodyguardsScreen]. With [returnResult] the
/// screen pops the chosen [BodyguardFilters] instead of opening the list.
final class SearchBodyguardsArgs {
  const SearchBodyguardsArgs({
    this.initialFilters,
    this.returnResult = false,
    this.lockCompany = false,
    this.lockArea = false,
    this.lockAvailability = false,
  });

  final BodyguardFilters? initialFilters;
  final bool returnResult;
  final bool lockCompany;

  /// Keeps [BodyguardFilters.area] from [initialFilters] read-only (e.g. the
  /// booking location when picking guards for a booking).
  final bool lockArea;

  /// Keeps availability read-only: the list is already narrowed to guards
  /// free for the booking's slots.
  final bool lockAvailability;
}

/// Screen 2: Search & Filter Bodyguards screen allowing customers to filter
/// by location/address, gender, hourly rate, rating, service type, availability, and company.
class SearchBodyguardsScreen extends StatelessWidget {
  static const route = '/search-bodyguards';

  final BodyguardFilters? initialFilters;
  final bool? returnResult;
  final bool? lockCompany;
  final bool lockArea;
  final bool lockAvailability;

  const SearchBodyguardsScreen({
    super.key,
    this.initialFilters,
    this.returnResult = false,
    this.lockCompany = false,
    this.lockArea = false,
    this.lockAvailability = false,
  });

  @override
  Widget build(BuildContext context) {
    // Hydrates the company chip when exactly one company is pre-selected.
    final ids = initialFilters?.companyIds ?? const <String>[];
    final companyId = ids.length == 1 ? ids.first : '';
    return BlocProvider(
      // Hydrates the pre-selected company chip when filters arrive with a companyId.
      create: (_) {
        final bloc = sl<CompanyDetailsBloc>(param1: companyId, param2: null);
        if (companyId.isNotEmpty) bloc.add(const CompanyDetailsStarted());
        return bloc;
      },
      child: _SearchBodyguardsView(
        initialFilters: initialFilters,
        returnResult: returnResult,
        lockCompany: lockCompany,
        lockArea: lockArea,
        lockAvailability: lockAvailability,
      ),
    );
  }
}

class _SearchBodyguardsView extends StatefulWidget {
  final BodyguardFilters? initialFilters;
  final bool? returnResult;
  final bool? lockCompany;
  final bool lockArea;
  final bool lockAvailability;

  const _SearchBodyguardsView({
    this.initialFilters,
    this.returnResult,
    this.lockCompany,
    this.lockArea = false,
    this.lockAvailability = false,
  });

  @override
  State<_SearchBodyguardsView> createState() => _SearchBodyguardsViewState();
}

class _SearchBodyguardsViewState extends State<_SearchBodyguardsView> {
  static const double _minRate = 0;
  static const double _maxRate = 300;

  late final ValueNotifier<GeoPlace?> _areaNotifier;
  final ValueNotifier<GenderType?> _genderFilterNotifier =
      ValueNotifier<GenderType?>(null);
  late final ValueNotifier<RangeValues> _rateRangeNotifier;
  late final ValueNotifier<double?> _selectedRatingNotifier;
  final ValueNotifier<List<ServiceModel>> _selectedServicesNotifier =
      ValueNotifier<List<ServiceModel>>([]);
  late final ValueNotifier<BodyguardAvailabilityStatus?>
  _selectedAvailabilityNotifier;
  final ValueNotifier<CompanySelection> _selectedCompaniesNotifier =
      ValueNotifier<CompanySelection>({});
  List<String> _selectedServiceIds = const [];

  static const List<GenderType?> _genderOptions = [null, ...GenderType.values];

  List<({String label, double? value})> _ratingOptions(BuildContext context) =>
      [
        (label: context.l10n.allRatings, value: null),
        (label: context.l10n.ratingAndAbove('4.5'), value: 4.5),
        (label: context.l10n.ratingAndAbove('4.0'), value: 4.0),
        (label: context.l10n.ratingAndAbove('3.5'), value: 3.5),
      ];

  /// "Not set" is a state of a guard's schedule, not something to search for.
  static const List<BodyguardAvailabilityStatus?> _availabilityOptions = [
    null,
    BodyguardAvailabilityStatus.available,
    BodyguardAvailabilityStatus.notAvailable,
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialFilters;
    _areaNotifier = ValueNotifier<GeoPlace?>(initial?.area);
    _genderFilterNotifier.value = initial?.gender;
    _rateRangeNotifier = ValueNotifier<RangeValues>(
      RangeValues(
        (initial?.minHourlyRate ?? _minRate).clamp(_minRate, _maxRate),
        (initial?.maxHourlyRate ?? _maxRate).clamp(_minRate, _maxRate),
      ),
    );
    _selectedRatingNotifier = ValueNotifier<double?>(initial?.minRating);
    _selectedAvailabilityNotifier = ValueNotifier<BodyguardAvailabilityStatus?>(
      initial?.availability,
    );
    _selectedCompaniesNotifier.value = {
      for (final id in initial?.companyIds ?? const <String>[]) id: null,
    };
    _selectedServiceIds = initial?.serviceIds ?? const [];
    _hydrateInitialSelections(initial);
  }

  Future<void> _hydrateInitialSelections(BodyguardFilters? initial) async {
    if (initial == null) return;

    if (initial.serviceIds != null && initial.serviceIds!.isNotEmpty) {
      final cubit = context.read<ServicesCatalogCubit>();
      if (cubit.state.dataOrNull == null) {
        await cubit.load();
      }
      final catalog = cubit.state.dataOrNull;
      if (catalog != null && mounted) {
        final idSet = initial.serviceIds!.toSet();
        _selectedServicesNotifier.value = catalog
            .where((s) => idSet.contains(s.id))
            .toList();
      }
    }
  }

  /// Hydration errors are ignored: the selected ids still preserve the selection.
  void _onCompanyHydrated(BuildContext context, CompanyDetailsState state) {
    final company = state.status.dataOrNull;
    final selection = _selectedCompaniesNotifier.value;
    if (company != null && selection.containsKey(company.id)) {
      _selectedCompaniesNotifier.value = {...selection, company.id: company};
    }
  }

  @override
  void dispose() {
    _areaNotifier.dispose();
    _genderFilterNotifier.dispose();
    _rateRangeNotifier.dispose();
    _selectedRatingNotifier.dispose();
    _selectedServicesNotifier.dispose();
    _selectedAvailabilityNotifier.dispose();
    _selectedCompaniesNotifier.dispose();
    super.dispose();
  }

  /// Every filter notifier, to rebuild the Clear button when one changes.
  late final Listenable _filterChanges = Listenable.merge([
    _areaNotifier,
    _genderFilterNotifier,
    _rateRangeNotifier,
    _selectedRatingNotifier,
    _selectedServicesNotifier,
    _selectedAvailabilityNotifier,
    _selectedCompaniesNotifier,
  ]);

  /// Whether the user has chosen anything that [_clearFilters] can undo.
  /// Filters the screen was opened with and locked do not count.
  bool get _hasAppliedFilters =>
      (!widget.lockArea && _areaNotifier.value != null) ||
      _genderFilterNotifier.value != null ||
      _rateRangeNotifier.value.start > _minRate ||
      _rateRangeNotifier.value.end < _maxRate ||
      _selectedRatingNotifier.value != null ||
      _selectedServicesNotifier.value.isNotEmpty ||
      _selectedServiceIds.isNotEmpty ||
      (!widget.lockAvailability &&
          _selectedAvailabilityNotifier.value != null) ||
      (!(widget.lockCompany ?? false) &&
          _selectedCompaniesNotifier.value.isNotEmpty);

  /// Puts every filter back to "any", except the ones the caller locked.
  void _clearFilters() {
    if (!widget.lockArea) _areaNotifier.value = null;
    _genderFilterNotifier.value = null;
    _rateRangeNotifier.value = const RangeValues(_minRate, _maxRate);
    _selectedRatingNotifier.value = null;
    _selectedServiceIds = const [];
    _selectedServicesNotifier.value = [];
    if (!widget.lockAvailability) _selectedAvailabilityNotifier.value = null;
    if (!(widget.lockCompany ?? false)) _selectedCompaniesNotifier.value = {};
  }

  BodyguardFilters _buildFilters() {
    final range = _rateRangeNotifier.value;
    final companyIds = _selectedCompaniesNotifier.value.keys.toList();
    final selectedServices = _selectedServicesNotifier.value;
    final serviceIds = selectedServices.isNotEmpty
        ? selectedServices.map((s) => s.id).toList()
        : (_selectedServiceIds.isNotEmpty ? _selectedServiceIds : null);

    // A chosen service area sorts nearest-first from it; without one the list
    // screen measures from the customer's location (featured → rating →
    // nearest).
    return BodyguardFilters.customerDefault
        .copyWith(
          ownership: companyIds.isNotEmpty
              ? BodyguardOwnership.companyManaged
              : BodyguardOwnership.solo,
          companyIds: companyIds.isEmpty ? null : companyIds,
          availability: _selectedAvailabilityNotifier.value,
          minHourlyRate: range.start > _minRate ? range.start : null,
          maxHourlyRate: range.end < _maxRate ? range.end : null,
          minRating: _selectedRatingNotifier.value,
          serviceIds: serviceIds,
          gender: _genderFilterNotifier.value,
        )
        .withArea(_areaNotifier.value);
  }

  void _onSearchPressed() {
    final filters = _buildFilters();
    if (widget.returnResult ?? false) {
      context.pop(filters);
      return;
    }
    context.push(
      BodyguardsListScreen.route,
      extra: BodyguardsListArgs(initialFilters: filters),
    );
  }

  Future<void> _pickCompany() async {
    if (widget.lockCompany ?? false) return;
    final result = await CompanyPickerSheet.show(
      context,
      selected: _selectedCompaniesNotifier.value,
    );
    if (result != null && mounted) _selectedCompaniesNotifier.value = result;
  }

  Future<void> _pickServices() async {
    final result = await ServicesPickerSheet.show(
      context,
      selectedServices: _selectedServicesNotifier.value,
      selectedServiceIds: _selectedServiceIds,
    );
    if (result != null && mounted) {
      _selectedServiceIds = result.map((s) => s.id).toList();
      _selectedServicesNotifier.value = result;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CompanyDetailsBloc, CompanyDetailsState>(
      listenWhen: (p, c) => !p.status.isSuccess && c.status.isSuccess,
      listener: _onCompanyHydrated,
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.transparent,
      appBar: AppAppBar.transparent(
        title: context.l10n.searchBodyguards,
        showBackIcon: true,
        alignTitle: AlignTitle.center,
        onBackTap: () => context.pop(),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: context.horizontalEdgeInsets,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppSpacing.sm.h,

                    // 1. Service area: nearest bodyguards first from it.
                    ValueListenableBuilder<GeoPlace?>(
                      valueListenable: _areaNotifier,
                      builder: (context, area, _) => ServiceAreaSearchField(
                        value: area,
                        isLocked: widget.lockArea,
                        onChanged: (place) => _areaNotifier.value = place,
                      ),
                    ),
                    AppSpacing.md.h,

                    // 2. Gender / Category Filter Tabs (All, Male, Female, Other)
                    ValueListenableBuilder<GenderType?>(
                      valueListenable: _genderFilterNotifier,
                      builder: (context, activeGender, _) {
                        return Row(
                          children: _genderOptions.map((gender) {
                            final isSelected = gender == activeGender;
                            final label = gender == null
                                ? 'All'
                                : gender.label(context.l10n);
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xxs,
                                ),
                                child: GestureDetector(
                                  onTap: () =>
                                      _genderFilterNotifier.value = gender,
                                  behavior: HitTestBehavior.opaque,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: isSelected
                                          ? context.colors.primaryGradient
                                          : null,
                                      color: isSelected
                                          ? null
                                          : const Color(0xFF141824),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isSelected
                                            ? context.colors.transparent
                                            : context.colors.outlineVariant
                                                  .withValues(alpha: 0.6),
                                        width: 1,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: context.textTheme.labelMedium
                                            ?.copyWith(
                                              fontWeight: isSelected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                            )
                                            .colour(
                                              isSelected
                                                  ? context.colors.onPrimary
                                                  : context
                                                        .colors
                                                        .onSurfaceVariant,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),

                    AppSpacing.lg.h,

                    // 4. Hourly Rate Filter Card with RangeSlider
                    QuickContainer(
                      w: double.infinity,
                      p: AppSpacing.md,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      color: context.colors.onPrimary,
                      border: Border.all(
                        color: context.colors.outlineVariant.withValues(
                          alpha: 0.5,
                        ),
                        width: 1,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              ValueListenableBuilder<RangeValues>(
                                valueListenable: _rateRangeNotifier,
                                builder: (context, range, _) {
                                  final isRateActive =
                                      range.start > _minRate ||
                                      range.end < _maxRate;
                                  return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        context.l10n.hourlyRate,
                                        style: context.textTheme.bodyMedium
                                            ?.medium()
                                            .colour(context.colors.onSurface),
                                      ),
                                      if (isRateActive) ...[
                                        AppSpacing.xs.w,
                                        _buildFilterDot(context),
                                      ],
                                    ],
                                  );
                                },
                              ),
                              ValueListenableBuilder<RangeValues>(
                                valueListenable: _rateRangeNotifier,
                                builder: (context, range, _) {
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: context.colors.primary.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.sm,
                                      ),
                                      border: Border.all(
                                        color: context.colors.primary
                                            .withValues(alpha: 0.4),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      // The top of the slider means no upper limit.
                                      '${range.start.round().toUsd} - ${range.end.round().toUsd}${range.end >= _maxRate ? '+' : ''}',
                                      style: context.textTheme.labelSmall
                                          ?.copyWith(fontSize: 11)
                                          .colour(context.colors.primary),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          AppSpacing.xs.h,

                          // Interactive Range Slider
                          Theme(
                            data: Theme.of(context).copyWith(
                              sliderTheme: SliderThemeData(
                                activeTrackColor: context.colors.primary,
                                inactiveTrackColor:
                                    context.colors.surfaceContainerHigh,
                                thumbColor: context.colors.primary,
                                overlayColor: context.colors.primary.withValues(
                                  alpha: 0.2,
                                ),
                                trackHeight: 3.5,
                                rangeThumbShape:
                                    const RoundRangeSliderThumbShape(
                                      enabledThumbRadius: 8,
                                    ),
                              ),
                            ),
                            child: ValueListenableBuilder<RangeValues>(
                              valueListenable: _rateRangeNotifier,
                              builder: (context, range, _) {
                                return RangeSlider(
                                  values: range,
                                  min: _minRate,
                                  max: _maxRate,
                                  divisions: 30,
                                  onChanged: (newRange) {
                                    _rateRangeNotifier.value = newRange;
                                  },
                                );
                              },
                            ),
                          ),

                          // Min / Center / Max Rate Labels
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                context.l10n.hourlyRateZeroShort,
                                style: context.textTheme.bodySmall
                                    ?.copyWith(fontSize: 10.5)
                                    .colour(
                                      context.colors.onSurfaceVariant
                                          .withValues(alpha: 0.6),
                                    ),
                              ),
                              Text(
                                context.l10n.hourlyRateMidShort,
                                style: context.textTheme.bodySmall
                                    ?.copyWith(fontSize: 10.5)
                                    .colour(
                                      context.colors.onSurfaceVariant
                                          .withValues(alpha: 0.6),
                                    ),
                              ),
                              Text(
                                context.l10n.hourlyRateMaxShort,
                                style: context.textTheme.bodySmall
                                    ?.copyWith(fontSize: 10.5)
                                    .colour(
                                      context.colors.onSurfaceVariant
                                          .withValues(alpha: 0.6),
                                    ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    AppSpacing.md.h,

                    // 5. Rating Selector Tile
                    ValueListenableBuilder<double?>(
                      valueListenable: _selectedRatingNotifier,
                      builder: (context, rating, _) {
                        final options = _ratingOptions(context);
                        final label = options
                            .firstWhere(
                              (opt) => opt.value == rating,
                              orElse: () => options.first,
                            )
                            .label;
                        return _buildFilterTile(
                          context,
                          icon: Icons.star_rounded,
                          title: context.l10n.rating,
                          displayValue: label,
                          isActive: rating != null,
                          onTap: () => _showRatingPicker(context),
                        );
                      },
                    ),
                    AppSpacing.md.h,

                    // 6. Services Selector Tile (Paginated Sheet)
                    ValueListenableBuilder<List<ServiceModel>>(
                      valueListenable: _selectedServicesNotifier,
                      builder: (context, services, _) {
                        final isServicesActive =
                            services.isNotEmpty ||
                            _selectedServiceIds.isNotEmpty;
                        final label = services.isEmpty
                            ? (_selectedServiceIds.isNotEmpty
                                  ? '${_selectedServiceIds.length} Selected'
                                  : context.l10n.allServices)
                            : services.map((s) => s.name).join(', ');
                        return _buildFilterTile(
                          context,
                          icon: Icons.verified_outlined,
                          title: context.l10n.services,
                          displayValue: label,
                          isActive: isServicesActive,
                          onTap: _pickServices,
                        );
                      },
                    ),
                    AppSpacing.md.h,

                    // 7. Availability Selector Tile (Enum + Any)
                    ValueListenableBuilder<BodyguardAvailabilityStatus?>(
                      valueListenable: _selectedAvailabilityNotifier,
                      builder: (context, availability, _) {
                        final isLocked = widget.lockAvailability;
                        final label = isLocked
                            ? context.l10n.availableForSelectedPeriod
                            : availability?.label ?? 'Any';
                        return _buildFilterTile(
                          context,
                          icon: Icons.schedule_rounded,
                          title: context.l10n.availability,
                          displayValue: label,
                          isActive: availability != null && !isLocked,
                          isLocked: isLocked,
                          onTap: () => _showAvailabilityPicker(context),
                        );
                      },
                    ),
                    AppSpacing.md.h,

                    // 8. Company Selector Tile (Paginated Sheet, locked on Company Detail)
                    ValueListenableBuilder<CompanySelection>(
                      valueListenable: _selectedCompaniesNotifier,
                      builder: (context, companies, _) {
                        final isLocked = widget.lockCompany ?? false;
                        final hasCompany = companies.isNotEmpty;
                        final namesKnown =
                            hasCompany && !companies.values.contains(null);
                        final label = namesKnown
                            ? companies.values
                                  .map((c) => c!.displayName)
                                  .join(', ')
                            : hasCompany && !isLocked
                            ? context.l10n.selectedCount(companies.length)
                            : isLocked
                            ? context.l10n.currentCompany
                            : context.l10n.allCompanies;
                        return _buildFilterTile(
                          context,
                          icon: Icons.business_rounded,
                          title: context.l10n.roleCompany,
                          displayValue: label,
                          isActive: hasCompany && !isLocked,
                          isLocked: isLocked,
                          onTap: _pickCompany,
                        );
                      },
                    ),

                    AppSpacing.xl.h,
                  ],
                ),
              ),
            ),

            // Bottom Pinned Search Button
            Padding(
              padding: context.horizontalEdgeInsets.add(
                const EdgeInsets.only(bottom: AppSpacing.lg),
              ),
              child: ListenableBuilder(
                listenable: _filterChanges,
                builder: (context, _) => Row(
                  spacing: AppSpacing.md,
                  children: [
                    if (_hasAppliedFilters)
                      Expanded(
                        child: AppButton(
                          text: context.l10n.clear,
                          type: ButtonType.secondaryOff,
                          height: 45,
                          size: ButtonSize.large,
                          onPressed: _clearFilters,
                        ),
                      ),
                    Expanded(
                      flex: 2,
                      child: AppButton(
                        text: context.l10n.search,
                        height: 45,
                        size: ButtonSize.large,
                        onPressed: _onSearchPressed,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterDot(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        color: context.colors.primary,
        shape: BoxShape.circle,
      ),
    );
  }

  Widget _buildFilterTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String displayValue,
    required VoidCallback onTap,
    bool isActive = false,
    bool isLocked = false,
  }) {
    return GestureDetector(
      onTap: isLocked ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: QuickContainer(
        w: double.infinity,
        p: AppSpacing.md,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        color: context.colors.onPrimary.withValues(
          alpha: isLocked ? 0.55 : 0.85,
        ),
        border: Border.all(
          color: context.colors.outlineVariant.withValues(alpha: 0.5),
          width: 1,
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: context.colors.primary),
            AppSpacing.sm.w,
            Text(title, style: context.textTheme.bodyMedium?.medium()),
            if (isActive) ...[AppSpacing.xs.w, _buildFilterDot(context)],
            AppSpacing.md.w,
            Expanded(
              child: Text(
                displayValue,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.bodySmall?.regular().colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
            ),
            AppSpacing.xs.w,
            Icon(
              isLocked
                  ? Icons.lock_outline_rounded
                  : Icons.chevron_right_rounded,
              size: isLocked ? 18 : 20,
              color: context.colors.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }

  void _showRatingPicker(BuildContext context) {
    _showGenericPicker<double?>(
      context,
      title: context.l10n.selectRating,
      currentValue: _selectedRatingNotifier.value,
      options: _ratingOptions(context)
          .map((opt) => (label: opt.label, value: opt.value))
          .toList(),
      onSelected: (val) => _selectedRatingNotifier.value = val,
    );
  }

  void _showAvailabilityPicker(BuildContext context) {
    _showGenericPicker<BodyguardAvailabilityStatus?>(
      context,
      title: context.l10n.selectAvailability,
      currentValue: _selectedAvailabilityNotifier.value,
      options: _availabilityOptions
          .map((opt) => (label: opt?.label ?? 'Any', value: opt))
          .toList(),
      onSelected: (val) => _selectedAvailabilityNotifier.value = val,
    );
  }

  void _showGenericPicker<T>(
    BuildContext context, {
    required String title,
    required T currentValue,
    required List<({String label, T value})> options,
    required ValueChanged<T> onSelected,
  }) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.colors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: context.colors.outlineVariant,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                ),
                AppSpacing.md.h,
                Text(
                  title,
                  style: context.textTheme.titleMedium?.bold().colour(
                    context.colors.onSurface,
                  ),
                ),
                AppSpacing.sm.h,
                ...options.map((opt) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      opt.label,
                      style: context.textTheme.bodyMedium?.colour(
                        context.colors.onSurface,
                      ),
                    ),
                    trailing: currentValue == opt.value
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: context.colors.primary,
                          )
                        : null,
                    onTap: () {
                      onSelected(opt.value);
                      Navigator.pop(sheetContext);
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }
}
