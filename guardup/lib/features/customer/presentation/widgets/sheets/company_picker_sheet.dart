import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_durations.dart';
import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/company/company.dart';
import '/shared/bloc/pagination/pagination_event.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/pagination/app_pagination.dart';
import '/shared/widgets/pagination/pagination.controller.dart';
import '/core/extensions/localization.extension.dart';

/// Companies picked in [CompanyPickerSheet], by id. The model is `null` for a
/// preselected company that was not tapped or listed in the sheet.
typedef CompanySelection = Map<String, CompanyModel?>;

/// Paginated, searchable modal bottom sheet for picking security companies.
class CompanyPickerSheet extends StatelessWidget {
  final CompanySelection selected;

  const CompanyPickerSheet({super.key, this.selected = const {}});

  /// The new selection (empty = any company), or `null` when dismissed.
  static Future<CompanySelection?> show(
    BuildContext context, {
    CompanySelection selected = const {},
  }) {
    return showModalBottomSheet<CompanySelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.colors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => BlocProvider(
        create: (_) =>
            sl<CompaniesBloc>()..add(const PaginationLoadRequested()),
        child: _CompanyPickerView(selected: selected),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<CompaniesBloc>()..add(const PaginationLoadRequested()),
      child: _CompanyPickerView(selected: selected),
    );
  }
}

class _CompanyPickerView extends StatefulWidget {
  final CompanySelection selected;

  const _CompanyPickerView({required this.selected});

  @override
  State<_CompanyPickerView> createState() => _CompanyPickerViewState();
}

class _CompanyPickerViewState extends State<_CompanyPickerView> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  late final PaginationController<CompanyModel> _paginationController;
  late final ValueNotifier<CompanySelection> _selection;

  @override
  void initState() {
    super.initState();
    _selection = ValueNotifier(Map.of(widget.selected));
    final bloc = context.read<CompaniesBloc>();
    _paginationController = PaginationController<CompanyModel>(
      initialState: bloc.state.pagination,
      onRefresh: () async => bloc.add(const PaginationLoadRequested()),
      onLoadMore: () async => bloc.add(const PaginationNextPageRequested()),
    );
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    _debounce?.cancel();
    _debounce = Timer(AppDurations.slow, () {
      if (!mounted) return;
      context.read<CompaniesBloc>().add(PaginationSearchChanged(query));
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _paginationController.dispose();
    _selection.dispose();
    super.dispose();
  }

  void _toggle(CompanyModel company) {
    final next = Map.of(_selection.value);
    if (next.containsKey(company.id)) {
      next.remove(company.id);
    } else {
      next[company.id] = company;
    }
    _selection.value = next;
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.72;

    return BlocListener<CompaniesBloc, CompaniesState>(
      listenWhen: (prev, curr) => prev.pagination != curr.pagination,
      listener: (_, state) =>
          _paginationController.updateState(state.pagination),
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        // As tall as its items, up to the limit.
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSpacing.md.h,
              Center(
                child: QuickContainer(
                  w: 36,
                  h: 4,
                  color: context.colors.outlineVariant,
                  radius: AppRadius.full,
                ),
              ),
              AppSpacing.md.h,
              Padding(
                padding: context.horizontalEdgeInsets,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.selectCompany,
                        style: context.textTheme.titleMedium?.bold().colour(
                          context.colors.onSurface,
                        ),
                      ),
                    ),
                    ValueListenableBuilder<CompanySelection>(
                      valueListenable: _selection,
                      builder: (context, selection, _) => selection.isEmpty
                          ? const SizedBox.shrink()
                          : TextButton(
                              onPressed: () => _selection.value = {},
                              child: Text(
                                context.l10n.allCompanies,
                                style: context.textTheme.labelMedium?.colour(
                                  context.colors.primary,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              AppSpacing.sm.h,
              Padding(
                padding: context.horizontalEdgeInsets,
                child: AppTextField.search(
                  controller: _searchController,
                  size: AppInputSize.small,
                  decoration: InputDecoration(
                    hintText: context.l10n.searchCompanies,
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.xl.toBorderRadius,
                      borderSide: BorderSide(
                        color: context.colors.outlineVariant,
                      ),
                    ),

                    fillColor: context.colors.surface,
                  ),
                  style: TextStyle(color: context.colors.onSurface),
                ),
              ),
              AppSpacing.sm.h,
              Flexible(
                child: AppPagination<CompanyModel>.list(
                  controller: _paginationController,
                  shrinkWrap: true,
                  scrollWhenShrunk: true,
                  padding:
                      context.horizontalEdgeInsets + AppSpacing.sm.yPadding,
                  separatorBuilder: (_, _) => AppSpacing.xs.h,
                  emptyBuilder: (context) => Center(
                    child: Padding(
                      padding: AppSpacing.xl.allPadding,
                      child: Text(
                        context.l10n.noCompaniesFound,
                        style: context.textTheme.bodyMedium?.colour(
                          context.colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  itemBuilder: (context, company, _) =>
                      ValueListenableBuilder<CompanySelection>(
                        valueListenable: _selection,
                        builder: (context, selection, _) {
                          final isSelected = selection.containsKey(company.id);
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xxs,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              side: BorderSide(
                                color: isSelected
                                    ? context.colors.primary
                                    : context.colors.outlineVariant.withValues(
                                        alpha: 0.4,
                                      ),
                              ),
                            ),
                            leading: CircleAvatar(
                              backgroundColor: context.colors.primary
                                  .withValues(alpha: 0.12),
                              child: Icon(
                                Icons.business_rounded,
                                size: AppSizes.iconSm,
                                color: context.colors.primary,
                              ),
                            ),
                            title: Text(
                              company.displayName,
                              style: context.textTheme.bodyMedium
                                  ?.medium()
                                  .colour(context.colors.onSurface),
                            ),
                            subtitle: Text(
                              company.experienceYearsFormatted,
                              style: context.textTheme.bodySmall?.colour(
                                context.colors.onSurfaceVariant,
                              ),
                            ),
                            trailing: Icon(
                              isSelected
                                  ? Icons.check_box_rounded
                                  : Icons.check_box_outline_blank_rounded,
                              color: isSelected
                                  ? context.colors.primary
                                  : context.colors.onSurfaceVariant,
                            ),
                            onTap: () => _toggle(company),
                          );
                        },
                      ),
                ),
              ),
              Padding(
                padding: context.horizontalEdgeInsets.add(
                  const EdgeInsets.only(
                    top: AppSpacing.sm,
                    bottom: AppSpacing.lg,
                  ),
                ),
                child: AppButton(
                  text: context.l10n.apply,
                  onPressed: () => Navigator.pop(context, _selection.value),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
