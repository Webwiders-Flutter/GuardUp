import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/riverpod.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/utils/banner_spec.dart';
import '/core/utils/validators.dart';
import '/shared/controllers/selection.controller.dart';
import '/shared/models/selectable_item.model.dart';
import '/shared/states/pagination.state.dart';
import '/shared/widgets/admin_layout/app_side_panel.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_dropdown.dart';
import '/shared/widgets/inputs/app_input_label.dart';
import '/shared/widgets/inputs/app_media_picker_card.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/sections/info_banner.dart';
import '../../data/models/ad_run.model.dart';
import '../../data/models/promotion_filters.model.dart';
import '../../data/models/promotion_request.model.dart';
import '../../di/promotion.providers.dart';

/// Publishes an ad on behalf of a company, without payment.
class PromotionFormScreen extends ConsumerStatefulWidget {
  const PromotionFormScreen({super.key, this.company});

  /// Preselected company.
  final PromotionCompanyFilter? company;

  /// Opens the form in the right-side slide-in panel.
  /// Resolves to `true` when the ad was published.
  static Future<bool?> showAsSidebar({
    required BuildContext context,
    PromotionCompanyFilter? company,
  }) {
    final formKey = GlobalKey<PromotionFormScreenState>();

    return AppSidePanel.show<bool>(
      context: context,
      title: 'Add Advertisement',
      subtitle: 'Publish a banner advertisement for a company, free of charge',
      body: PromotionFormScreen(key: formKey, company: company),
      saveLabel: 'Publish Advertisement',
      onSave: (_) async => await formKey.currentState?.submit() ?? false,
    );
  }

  @override
  ConsumerState<PromotionFormScreen> createState() =>
      PromotionFormScreenState();
}

class PromotionFormScreenState extends ConsumerState<PromotionFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _startController = TextEditingController();
  final TextEditingController _endController = TextEditingController();
  final SelectionController<String> _companySelection =
      SelectionController<String>([], isSingleSelection: true);

  DateTime? _startDate;
  DateTime? _endDate;
  XFile? _banner;

  String? get _companyId => _companySelection.value.firstOrNull;

  @override
  void initState() {
    super.initState();
    final company = widget.company;
    if (company != null) {
      _companySelection.value = [company.id];
      _companyController.text = company.name;
    }
  }

  @override
  void dispose() {
    _companyController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _startController.dispose();
    _endController.dispose();
    _companySelection.dispose();
    super.dispose();
  }

  /// Submits the form. Returns `true` if the ad was published.
  Future<bool> submit() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    final companyId = _companyId;
    final startDate = _startDate;
    final endDate = _endDate;
    if (!isValid || companyId == null || startDate == null || endDate == null) {
      return false;
    }

    final saved = await ref
        .read(promotionFormControllerProvider.notifier)
        .publish(
          PromotionRequest(
            companyId: companyId,
            title: _titleController.text,
            description: _descriptionController.text,
            startDate: startDate,
            endDate: endDate,
          ),
          _banner,
        );
    if (!mounted) return false;

    ref
        .read(promotionFormControllerProvider)
        .handleResult(
          successMessage: 'Advertisement published',
          fallbackErrorMessage: 'Failed to publish advertisement',
        );
    return saved;
  }

  Future<PaginationState<SelectableItem<String, String>>> _loadCompanies({
    String? value,
    bool forceRefresh = false,
  }) async {
    final state = await ref
        .read(promotionFormControllerProvider.notifier)
        .loadCompanies(search: value?.trim() ?? '', refresh: forceRefresh);

    return PaginationState<SelectableItem<String, String>>(
      items: [
        for (final company in state.items)
          SelectableItem(
            id: company.id,
            data: company.companyName ?? 'Unknown company',
          ),
      ],
      hasError: state.hasError,
      hasLoadMoreError: state.hasLoadMoreError,
      page: state.page,
      pageSize: state.pageSize,
      total: state.total,
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final today = DateTime.now().startOfDay;
    final latest = DateTime(today.year + 2, today.month, today.day);
    final companyId = _companyId;
    // The days this company's other ads take cannot be picked.
    var runs = const <AdRun>[];
    if (companyId != null) {
      try {
        runs = await ref.read(companyAdRunsProvider(companyId).future);
      } catch (_) {
        // Publishing checks the dates again.
      }
      if (!mounted) return;
    }

    final start = _startDate;
    final followsStart = !isStart && start != null && !runs.isTaken(start);
    final first = followsStart ? start : today;
    final last = followsStart ? runs.lastFreeEnd(start, latest) : latest;
    final free = runs.firstFreeDay(first, last);
    if (free == null) {
      AppSnackbar.error('This company has no free dates.');
      return;
    }
    final current = isStart ? _startDate : _endDate;
    final isCurrentValid =
        current != null &&
        !current.isBefore(first) &&
        !current.isAfter(last) &&
        !runs.isTaken(current);
    final picked = await showDatePicker(
      context: context,
      initialDate: isCurrentValid ? current : free,
      firstDate: first,
      lastDate: last,
      selectableDayPredicate: (day) => !runs.isTaken(day),
    );
    if (picked == null || !mounted) return;

    if (isStart) {
      _startDate = picked;
      _startController.text = picked.postDate;
      // An end date before the new start date has to be picked again.
      if (_endDate?.isBefore(picked) ?? false) {
        _endDate = null;
        _endController.clear();
      }
    } else {
      _endDate = picked;
      _endController.text = picked.postDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the controller alive while the form is open.
    ref.watch(promotionFormControllerProvider);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppFieldLabel(text: 'Company', isRequired: true),
          AppSpacing.xs.h,
          AppDropdown<String>(
            controller: _companySelection,
            items: const [],
            isSearchEnabled: true,
            onLoad: _loadCompanies,
            onItemTap: (labels) =>
                _companyController.text = labels.firstOrNull ?? '',
            target: (key) => AppTextField(
              key: key,
              controller: _companyController,
              readOnly: true,
              validator: (value) =>
                  Validators.required(context, value, fieldName: 'Company'),
              decoration: const InputDecoration(
                hintText: 'Search and select a company',
                suffixIcon: Icon(Icons.arrow_drop_down_rounded),
              ),
            ),
          ),
          _BookedDatesNote(selection: _companySelection),
          AppSpacing.lg.h,
          AppMediaPickerCard(
            title: 'Banner',
            description:
                'Optional. PNG, JPG or WEBP, 16:9, at least '
                '${BannerSpec.minWidth} × ${BannerSpec.minHeight} px (max. 5 MB)',
            validateFile: (file) async => await BannerSpec.accepts(file)
                ? null
                : 'The banner must be 16:9 and at least '
                      '${BannerSpec.minWidth} × ${BannerSpec.minHeight} px.',
            allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
            onPicked: (file) => _banner = file,
          ),
          AppSpacing.lg.h,
          const AppFieldLabel(text: 'Title', isRequired: true),
          AppSpacing.xs.h,
          AppTextField(
            controller: _titleController,
            textCapitalization: TextCapitalization.sentences,
            validator: (value) =>
                Validators.required(context, value, fieldName: 'Title'),
            decoration: const InputDecoration(
              hintText: 'e.g. 24/7 event security',
            ),
          ),
          AppSpacing.lg.h,
          const AppFieldLabel(text: 'Description', isRequired: false),
          AppSpacing.xs.h,
          AppTextField(
            controller: _descriptionController,
            maxLines: 4,
            maxLength: BannerSpec.descriptionMaxLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'What the company offers',
            ),
          ),
          AppSpacing.lg.h,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.md,
            children: [
              Expanded(
                child: _DateField(
                  label: 'Start Date',
                  controller: _startController,
                  onTap: () => _pickDate(isStart: true),
                ),
              ),
              Expanded(
                child: _DateField(
                  label: 'End Date',
                  controller: _endController,
                  onTap: () => _pickDate(isStart: false),
                ),
              ),
            ],
          ),
          AppSpacing.xl.h,
        ],
      ),
    );
  }
}

/// Lists the days the selected company's other ads take.
class _BookedDatesNote extends StatelessWidget {
  const _BookedDatesNote({required this.selection});

  final SelectionController<String> selection;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<String>>(
      valueListenable: selection,
      builder: (context, selected, _) {
        final companyId = selected.firstOrNull;
        if (companyId == null) return const SizedBox.shrink();

        return Consumer(
          builder: (context, ref, _) {
            final runs = ref.watch(companyAdRunsProvider(companyId)).value;
            if (runs == null || runs.isEmpty) return const SizedBox.shrink();
            final dates = [
              for (final run in runs)
                '${run.start.postDate} – ${run.end.postDate}',
            ].join(', ');

            return Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: InfoBanner(
                iconData: Icons.info_outline_rounded,
                color: context.colors.warning,
                description:
                    'Dates already taken by this company\'s advertisements: '
                    '$dates.',
              ),
            );
          },
        );
      },
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.controller,
    required this.onTap,
  });

  final String label;
  final TextEditingController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppFieldLabel(text: label, isRequired: true),
        AppSpacing.xs.h,
        AppTextField(
          controller: controller,
          readOnly: true,
          onTap: onTap,
          validator: (value) =>
              Validators.required(context, value, fieldName: label),
          decoration: const InputDecoration(
            hintText: 'Select date',
            suffixIcon: Icon(Icons.calendar_today_outlined),
          ),
        ),
      ],
    );
  }
}
