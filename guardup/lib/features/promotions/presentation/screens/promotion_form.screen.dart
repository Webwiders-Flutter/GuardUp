import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/company.extension.dart';
import '/core/extensions/timezone.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/state/api_state.dart';
import '/core/utils/banner_spec.dart';
import '/core/utils/validators.dart';
import '/features/auth/auth.dart';
import '/features/payments/data/enums/transaction_reference_type.enum.dart';
import '/features/payments/data/enums/transaction_type.enum.dart';
import '/features/payments/data/models/transaction.model.dart';
import '/features/payments/presentation/screens/payment_success.screen.dart';
import '/features/settings/settings.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_media_picker_sheet.dart';
import '/shared/widgets/inputs/app_text_field.dart';
import '/shared/widgets/misc/app_input_label.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/sections/app_image.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../bloc/booked_ad_dates/booked_ad_dates_cubit.dart';
import '../../bloc/promotion_form/promotion_form_bloc.dart';
import '../../data/models/ad_run.model.dart';
import '../../data/models/promotion.model.dart';
import '../widgets/promo_banner.widget.dart';

/// Route arguments of [PromotionFormScreen]; none means a blank new ad.
class PromotionFormArgs {
  const PromotionFormArgs({this.promotion, this.repostOf});

  /// The ad being edited.
  final PromotionModel? promotion;

  /// An old ad whose details prefill a new one.
  final PromotionModel? repostOf;
}

/// Create a new ad (fill in, pay, publish) or edit one.
///
/// Pops `true` after saving.
class PromotionFormScreen extends StatelessWidget {
  static const route = '/promotion-form';

  const PromotionFormScreen({super.key, this.args = const PromotionFormArgs()});

  final PromotionFormArgs args;

  @override
  Widget build(BuildContext context) {
    final company = context.read<AuthBloc>().state.user?.company;
    if (company == null) {
      return Scaffold(
        appBar: AppAppBar.transparent(title: context.l10n.createAd),
        body: const AppStateView.error(),
      );
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<PromotionFormBloc>(
            param1: company.id,
            param2: (promotion: args.promotion, repostOf: args.repostOf),
          ),
        ),
        BlocProvider(
          // Only a new ad picks dates.
          create: (_) {
            final cubit = sl<BookedAdDatesCubit>(param1: company.id);
            if (args.promotion == null) cubit.load();
            return cubit;
          },
          lazy: false,
        ),
      ],
      child: _PromotionFormView(
        promotion: args.promotion,
        repostOf: args.repostOf,
        companyName: company.displayName,
      ),
    );
  }
}

class _PromotionFormView extends StatefulWidget {
  const _PromotionFormView({
    required this.companyName,
    this.promotion,
    this.repostOf,
  });

  final String companyName;
  final PromotionModel? promotion;
  final PromotionModel? repostOf;

  @override
  State<_PromotionFormView> createState() => _PromotionFormViewState();
}

class _PromotionFormViewState extends State<_PromotionFormView> {
  static const _titleMaxLength = 50;
  static const _latestStart = Duration(days: 90);

  /// Matches `set_promotion_terms()`.
  static const _maxDays = 90;

  final _formKey = GlobalKey<FormState>();

  /// The ad whose details prefill the form.
  late final PromotionModel? _source = widget.promotion ?? widget.repostOf;

  // Debug builds prefill a blank ad to speed up testing.
  late final _titleController = TextEditingController(
    text: _source?.title,
    // ??
    // (kDebugMode ? 'Premium security for every occasion' : null),
  );
  late final _descriptionController = TextEditingController(
    text: _source != null
        ? _source.description
        : (kDebugMode
              ? 'Verified bodyguards for events, travel and personal safety.'
              : null),
  );

  /// The first and, once picked, last day a new ad runs.
  late final _dates = ValueNotifier<({DateTime start, DateTime? end})>((
    start: _today,
    end: null,
  ));

  /// Today on the company's clock: run dates are days there.
  DateTime get _today =>
      context.read<AuthBloc>().state.user?.company?.timezone.todayIn() ??
      DateUtils.dateOnly(DateTime.now());

  bool get _isNew => widget.promotion == null;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _dates.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final image = await AppMediaPickerSheet.show(
      context: context,
      // Not cropped: the picture has to be 16:9 already.
      maxWidth: BannerSpec.maxWidth.toDouble(),
    );
    if (image == null || !mounted) return;
    final fits = await BannerSpec.accepts(image);
    if (!mounted) return;
    if (!fits) {
      AppSnackbar.error(
        context.l10n.bannerSizeInvalid(
          BannerSpec.minWidth,
          BannerSpec.minHeight,
        ),
      );
      return;
    }
    context.read<PromotionFormBloc>().add(PromotionFormImagePicked(image));
  }

  /// The days already taken; `null` until loaded.
  List<AdRun>? get _bookedRuns =>
      context.read<BookedAdDatesCubit>().state.dataOrNull;

  /// Moves a selection that is taken to the first free day.
  void _fitDates(List<AdRun> runs) {
    final (:start, :end) = _dates.value;
    final isFree = !runs.isTaken(start) && !runs.overlaps(start, end ?? start);
    if (isFree) return;
    final today = _today;
    final free = runs.firstFreeDay(today, today.add(_latestStart));
    _dates.value = (start: free ?? start, end: null);
  }

  Future<void> _pickStartDate() async {
    final runs = _bookedRuns;
    if (runs == null) return;
    final today = _today;
    final latest = today.add(_latestStart);
    final free = runs.firstFreeDay(today, latest);
    if (free == null) {
      AppSnackbar.error(context.l10n.noFreeAdDates);
      return;
    }
    final current = _dates.value.start;
    final picked = await showDatePicker(
      context: context,
      initialDate: runs.isTaken(current) ? free : current,
      firstDate: today,
      lastDate: latest,
      selectableDayPredicate: (day) => !runs.isTaken(day),
    );
    if (picked == null || !mounted) return;
    final end = _dates.value.end;
    // An end date that no longer fits has to be picked again.
    final keepsEnd =
        end != null &&
        !end.isBefore(picked) &&
        picked.daysThrough(end) <= _maxDays &&
        !runs.overlaps(picked, end);
    _dates.value = (start: picked, end: keepsEnd ? end : null);
  }

  Future<void> _pickEndDate() async {
    final runs = _bookedRuns;
    final (:start, :end) = _dates.value;
    if (runs == null || runs.isTaken(start)) return;
    final last = runs.lastFreeEnd(
      start,
      DateTime(start.year, start.month, start.day + _maxDays - 1),
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: end ?? start,
      firstDate: start,
      lastDate: last,
    );
    if (picked == null || !mounted) return;
    _dates.value = (start: start, end: picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final bloc = context.read<PromotionFormBloc>();
    final (:start, :end) = _dates.value;

    if (_isNew) {
      final runs = _bookedRuns;
      if (runs == null) return;
      if (runs.overlaps(start, end ?? start)) {
        AppSnackbar.error(context.l10n.adDatesTaken);
        return;
      }
      if (end == null) {
        AppSnackbar.error(context.l10n.chooseAdEndDate);
        return;
      }
      final fee = context.read<AdminSettingsCubit>().settings.adFee;
      final days = start.daysThrough(end);
      if (fee > 0) {
        final result = await AppPopup.show(
          context: context,
          title: context.l10n.payAndPublishTitle,
          message: context.l10n.payAndPublishMessage(days, (fee * days).toUsd),
          icon: Icons.campaign_outlined,
        );
        if (result?.action != PopupAction.confirm || !mounted) return;
      }
    }

    bloc.add(
      PromotionFormSubmitted(
        title: _titleController.text,
        description: _descriptionController.text,
        startDate: _isNew ? start : null,
        endDate: _isNew ? end : null,
      ),
    );
  }

  /// The receipt of a paid ad; "Next" (or back) then returns to the ad list.
  Future<void> _showPaymentSuccess(PromotionModel ad) async {
    await context.push(
      PaymentSuccessScreen.route,
      extra: PaymentSuccessArgs(
        user: context.read<AuthBloc>().state.user,
        transaction: TransactionModel(
          id: ad.id,
          amount: ad.amount,
          type: TransactionType.debit,
          title: ad.title,
          dateTime: ad.createdAt ?? DateTime.now(),
          referenceId: ad.id,
          referenceType: TransactionReferenceType.promotion,
          promotion: ad,
        ),
      ),
    );
    if (mounted) context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    // The price shown must be the real one, so a new ad waits for it.
    final settings = context.watch<AdminSettingsCubit>().state.dataOrNull;

    final bookedDates = context.watch<BookedAdDatesCubit>().state;

    return BlocConsumer<PromotionFormBloc, PromotionFormState>(
      listenWhen: (previous, current) =>
          previous.submitStatus != current.submitStatus,
      listener: (context, state) {
        if (state.submitStatus.isSuccess) {
          final saved = state.submitStatus.dataOrNull;
          if (_isNew && saved != null && saved.amount > 0) {
            _showPaymentSuccess(saved);
            return;
          }
          if (saved == null) {
            // Paid, but the webhook has not published the ad yet.
            AppSnackbar.info(context.l10n.adPaymentReceived);
          } else {
            AppSnackbar.success(
              _isNew ? context.l10n.adPublished : context.l10n.adUpdated,
            );
          }
          context.pop(true);
        } else if (state.submitStatus.isFailure) {
          // The dates may have been taken meanwhile.
          if (_isNew) context.read<BookedAdDatesCubit>().load();
          AppSnackbar.error(
            context.apiErrorText(
              state.submitStatus.errorOrNull,
              fallback: state.submitStatus.errorMessageOrNull,
            ),
          );
        }
      },
      builder: (context, state) {
        final canSubmit =
            !_isNew || (settings != null && bookedDates.isSuccess);

        return BlocListener<BookedAdDatesCubit, ApiState<List<AdRun>>>(
          listener: (context, state) {
            final runs = state.dataOrNull;
            if (runs != null) _fitDates(runs);
          },
          child: _buildForm(context, state, settings?.adFee, canSubmit),
        );
      },
    );
  }

  Widget _buildForm(
    BuildContext context,
    PromotionFormState state,
    double? fee,
    bool canSubmit,
  ) {
    final bookedDates = context.watch<BookedAdDatesCubit>().state;

    return Scaffold(
      appBar: AppAppBar.transparent(
        title: _isNew ? context.l10n.createAd : context.l10n.editAd,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Named, so it is not mistaken for an input.
                Text(
                  context.l10n.adPreview,
                  style: context.textTheme.titleSmall?.semiBold(),
                ),
                AppSpacing.xxs.h,
                Text(
                  context.l10n.adPreviewHint,
                  style: context.textTheme.bodySmall?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
                AppSpacing.md.h,
                _Preview(
                  titleController: _titleController,
                  descriptionController: _descriptionController,
                  companyName: widget.companyName,
                  image: _bannerImage(state),
                ),
                AppSpacing.md.h,
                Row(
                  spacing: AppSpacing.sm,
                  children: [
                    Expanded(
                      child: AppButton(
                        text: _hasBanner(state)
                            ? context.l10n.changeBannerImage
                            : context.l10n.chooseBannerImage,
                        type: ButtonType.secondaryPrimary,
                        size: ButtonSize.normal,
                        leading: const Icon(Icons.image_outlined),
                        onPressed: _pickImage,
                      ),
                    ),
                    if (_hasBanner(state))
                      AppButton(
                        text: context.l10n.removeBanner,
                        type: ButtonType.text,
                        size: ButtonSize.normal,
                        isFlexible: true,
                        onPressed: () => context.read<PromotionFormBloc>().add(
                          const PromotionFormImageRemoved(),
                        ),
                      ),
                  ],
                ),
                if (!_hasBanner(state)) ...[
                  AppSpacing.xs.h,
                  Text(
                    context.l10n.bannerIsOptional,
                    textAlign: TextAlign.center,
                    style: context.textTheme.bodySmall?.colour(
                      context.colors.onSurfaceVariant,
                    ),
                  ),
                ],
                AppSpacing.lg.h,
                Divider(height: 1, color: context.colors.outlineVariant),
                AppSpacing.xl.h,
                AppFieldLabel(text: context.l10n.adTitle, isRequired: true),
                AppSpacing.sm.h,
                AppTextField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    hintText: context.l10n.adTitleHint,
                    fillColor: context.colors.onPrimary,
                  ),
                  style: TextStyle(color: context.colors.onSurface),
                  maxLength: _titleMaxLength,
                  textInputAction: TextInputAction.next,
                  validator: (value) => Validators.required(context, value),
                ),
                AppSpacing.xxl.h,
                AppFieldLabel(
                  text: context.l10n.adDescription,
                  isOptional: true,
                ),
                AppSpacing.sm.h,
                AppTextField(
                  controller: _descriptionController,
                  decoration: InputDecoration(
                    hintText: context.l10n.adDescriptionHint,
                    fillColor: context.colors.onPrimary,
                  ),
                  style: TextStyle(color: context.colors.onSurface),
                  maxLength: BannerSpec.descriptionMaxLength,
                  maxLines: 4,
                  minLines: 4,
                  textInputAction: TextInputAction.done,
                ),
                if (_isNew) ...[
                  AppSpacing.xl.h,
                  AppFieldLabel(
                    text: context.l10n.adDatesAndPrice,
                    isRequired: true,
                  ),
                  AppSpacing.sm.h,
                  _Terms(
                    dates: _dates,
                    onPickStartDate: _pickStartDate,
                    onPickEndDate: _pickEndDate,
                    fee: fee,
                  ),
                  AppSpacing.sm.h,
                  if (bookedDates.isFailure)
                    QuickContainer(
                      onTap: context.read<BookedAdDatesCubit>().load,
                      child: Text(
                        context.l10n.adBookedDatesUnavailable,
                        textAlign: TextAlign.center,
                        style: context.textTheme.bodySmall?.colour(
                          context.colors.error,
                        ),
                      ),
                    )
                  else if (bookedDates.dataOrNull?.isNotEmpty ?? false)
                    Text(
                      context.l10n.adBookedDatesNote,
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodySmall?.colour(
                        context.colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
          child: ValueListenableBuilder(
            valueListenable: _dates,
            builder: (context, dates, _) => AppButton(
              text: _submitText(fee ?? 0, dates),
              enabled: canSubmit,
              isLoading: state.submitStatus.isLoading,
              onPressed: _submit,
            ),
          ),
        ),
      ),
    );
  }

  String _submitText(double fee, ({DateTime start, DateTime? end}) dates) {
    if (!_isNew) return context.l10n.saveChanges;
    if (fee <= 0) return context.l10n.publishAd;
    final end = dates.end;
    // Without an end date there is no total yet.
    if (end == null) return context.l10n.publishAd;
    return context.l10n.payAndPublish(
      (fee * dates.start.daysThrough(end)).toUsd,
    );
  }

  String? _savedBanner(PromotionFormState state) =>
      state.isBannerRemoved ? null : _source?.bannerUrl;

  bool _hasBanner(PromotionFormState state) =>
      state.pickedImage != null || _savedBanner(state) != null;

  Widget? _bannerImage(PromotionFormState state) {
    final picked = state.pickedImage;
    if (picked != null) {
      return AppImage.xFile(
        xFile: picked,
        width: double.infinity,
        height: double.infinity,
      );
    }
    final url = _savedBanner(state);
    if (url == null) return null;
    return AppImage.network(
      imageUrl: url,
      width: double.infinity,
      height: double.infinity,
    );
  }
}

/// The banner exactly as customers will see it, updated while typing.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.titleController,
    required this.descriptionController,
    required this.companyName,
    required this.image,
  });

  final TextEditingController titleController;
  final TextEditingController descriptionController;
  final String companyName;
  final Widget? image;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: Listenable.merge([titleController, descriptionController]),
        builder: (context, _) => PromoBanner(
          image: image,
          title: titleController.text.trim().isEmpty
              ? context.l10n.adTitle
              : titleController.text.trim(),
          description: descriptionController.text,
          companyName: companyName,
          onBookNow: () {},
        ),
      ),
    );
  }
}

/// Run dates and price of a new ad.
class _Terms extends StatelessWidget {
  const _Terms({
    required this.dates,
    required this.onPickStartDate,
    required this.onPickEndDate,
    this.fee,
  });

  final ValueNotifier<({DateTime start, DateTime? end})> dates;
  final VoidCallback onPickStartDate;
  final VoidCallback onPickEndDate;

  /// Price of one day; `null` while it is not loaded.
  final double? fee;

  @override
  Widget build(BuildContext context) {
    final fee = this.fee;

    return WrapperCard(
      borderRadius: AppRadius.lg,
      child: ValueListenableBuilder(
        valueListenable: dates,
        builder: (context, value, _) {
          final (:start, :end) = value;
          final days = end == null ? null : start.daysThrough(end);

          return Column(
            spacing: AppSpacing.sm,
            children: [
              QuickContainer(
                onTap: onPickStartDate,
                child: _TermRow(
                  label: context.l10n.adStartDate,
                  value: start.isToday
                      ? context.l10n.today
                      : start.readableDate,
                  icon: Icons.calendar_today_outlined,
                ),
              ),
              QuickContainer(
                onTap: onPickEndDate,
                child: _TermRow(
                  label: context.l10n.adEndDate,
                  value: end?.readableDate ?? context.l10n.selectDate,
                  icon: Icons.calendar_today_outlined,
                ),
              ),
              if (fee == null)
                QuickContainer(
                  onTap: context.read<AdminSettingsCubit>().refresh,
                  child: Text(
                    context.l10n.adPriceUnavailable,
                    style: context.textTheme.bodySmall?.colour(
                      context.colors.error,
                    ),
                  ),
                )
              else ...[
                _TermRow(label: context.l10n.adFee, value: fee.toUsd),
                if (days != null) ...[
                  _TermRow(
                    label: context.l10n.adDuration,
                    value: context.l10n.adDurationDays(days),
                  ),
                  _TermRow(
                    label: context.l10n.total,
                    value: (fee * days).toUsd,
                  ),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TermRow extends StatelessWidget {
  const _TermRow({required this.label, required this.value, this.icon});

  final String label;
  final String value;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: context.textTheme.bodySmall?.colour(
              context.colors.onSurfaceVariant,
            ),
          ),
        ),
        Text(value, style: context.textTheme.bodyMedium?.semiBold()),
        if (icon != null) ...[
          AppSpacing.sm.w,
          Icon(icon, size: AppSizes.iconSm, color: context.colors.primary),
        ],
      ],
    );
  }
}
