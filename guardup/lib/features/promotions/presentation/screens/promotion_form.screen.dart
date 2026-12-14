import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/company.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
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
import '../../bloc/promotion_form/promotion_form_bloc.dart';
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

    return BlocProvider(
      create: (_) => sl<PromotionFormBloc>(
        param1: company.id,
        param2: (promotion: args.promotion, repostOf: args.repostOf),
      ),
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
  static const _descriptionMaxLength = 120;
  static const _latestStart = Duration(days: 90);

  final _formKey = GlobalKey<FormState>();

  /// The ad whose details prefill the form.
  late final PromotionModel? _source = widget.promotion ?? widget.repostOf;

  // Debug builds prefill a blank ad to speed up testing.
  late final _titleController = TextEditingController(
    text:
        _source?.title ??
        (kDebugMode ? 'Premium security for every occasion' : null),
  );
  late final _descriptionController = TextEditingController(
    text: _source != null
        ? _source.description
        : (kDebugMode
              ? 'Verified bodyguards for events, travel and personal safety.'
              : null),
  );

  /// `null` means "start today", decided by the database.
  final _startDate = ValueNotifier<DateTime?>(null);

  bool get _isNew => widget.promotion == null;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _startDate.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final image = await AppMediaPickerSheet.show(
      context: context,
      allowCrop: true,
      lockAspectRatio: true,
      aspectRatioPresets: const [CropAspectRatioPreset.ratio16x9],
    );
    if (image == null || !mounted) return;
    context.read<PromotionFormBloc>().add(PromotionFormImagePicked(image));
  }

  Future<void> _pickStartDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate.value ?? today,
      firstDate: today,
      lastDate: today.add(_latestStart),
    );
    if (picked == null || !mounted) return;
    _startDate.value = picked == today ? null : picked;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final bloc = context.read<PromotionFormBloc>();

    if (_isNew) {
      final settings = context.read<AdminSettingsCubit>().settings;
      if (settings.adFee > 0) {
        final result = await AppPopup.show(
          context: context,
          title: context.l10n.payAndPublishTitle,
          message: context.l10n.payAndPublishMessage(
            settings.adDurationDays,
            settings.adFee.toUsd,
          ),
          icon: Icons.campaign_outlined,
        );
        if (result?.action != PopupAction.confirm || !mounted) return;
      }
    }

    bloc.add(
      PromotionFormSubmitted(
        title: _titleController.text,
        description: _descriptionController.text,
        startDate: _startDate.value,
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
          AppSnackbar.success(
            _isNew ? context.l10n.adPublished : context.l10n.adUpdated,
          );
          context.pop(true);
        } else if (state.submitStatus.isFailure) {
          AppSnackbar.error(
            context.apiErrorText(
              state.submitStatus.errorOrNull,
              fallback: state.submitStatus.errorMessageOrNull,
            ),
          );
        }
      },
      builder: (context, state) {
        final canSubmit = !_isNew || settings != null;
        final submitText = !_isNew
            ? context.l10n.saveChanges
            : (settings?.adFee ?? 0) > 0
            ? context.l10n.payAndPublish(settings!.adFee.toUsd)
            : context.l10n.publishAd;

        return Scaffold(
          appBar: AppAppBar.transparent(
            title: _isNew ? context.l10n.createAd : context.l10n.editAd,
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Preview(
                      titleController: _titleController,
                      descriptionController: _descriptionController,
                      companyName: widget.companyName,
                      image: _bannerImage(state),
                    ),
                    AppSpacing.sm.h,
                    AppButton(
                      text: context.l10n.chooseBannerImage,
                      type: ButtonType.secondaryPrimary,
                      size: ButtonSize.normal,
                      onPressed: _pickImage,
                    ),
                    if (_hasBanner(state))
                      AppButton(
                        text: context.l10n.removeBanner,
                        type: ButtonType.text,
                        size: ButtonSize.small,
                        onPressed: () => context.read<PromotionFormBloc>().add(
                          const PromotionFormImageRemoved(),
                        ),
                      )
                    else
                      Padding(
                        padding: AppSpacing.xs.tPadding,
                        child: Text(
                          context.l10n.bannerIsOptional,
                          textAlign: TextAlign.center,
                          style: context.textTheme.bodySmall?.colour(
                            context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    AppSpacing.xl.h,
                    AppFieldLabel(text: context.l10n.adTitle, isRequired: true),
                    AppSpacing.sm.h,
                    AppTextField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        hintText: context.l10n.adTitleHint,
                        fillColor: context.colors.onPrimary,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: AppRadius.md.toBorderRadius,
                          borderSide: BorderSide(
                            color: context.colors.outlineVariant,
                          ),
                        ),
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
                      maxLength: _descriptionMaxLength,
                      maxLines: 4,
                      minLines: 4,
                      textInputAction: TextInputAction.done,
                    ),
                    if (_isNew) ...[
                      AppSpacing.md.h,
                      _Terms(
                        startDate: _startDate,
                        onPickStartDate: _pickStartDate,
                        fee: settings?.adFee,
                        durationDays: settings?.adDurationDays,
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
              child: AppButton(
                text: submitText,
                enabled: canSubmit,
                isLoading: state.submitStatus.isLoading,
                onPressed: _submit,
              ),
            ),
          ),
        );
      },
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
    return SizedBox(
      height: AppSizes.promoBanner,
      child: IgnorePointer(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: AppSizes.promoBannerMaxTextScale,
          child: ListenableBuilder(
            listenable: Listenable.merge([
              titleController,
              descriptionController,
            ]),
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
        ),
      ),
    );
  }
}

/// Price, run length and start date of a new ad.
class _Terms extends StatelessWidget {
  const _Terms({
    required this.startDate,
    required this.onPickStartDate,
    this.fee,
    this.durationDays,
  });

  final ValueNotifier<DateTime?> startDate;
  final VoidCallback onPickStartDate;
  final double? fee;
  final int? durationDays;

  @override
  Widget build(BuildContext context) {
    final fee = this.fee;
    final days = durationDays;

    return WrapperCard(
      borderRadius: AppRadius.lg,
      child: Column(
        children: [
          if (fee == null || days == null)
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
            AppSpacing.sm.h,
            _TermRow(
              label: context.l10n.adDuration,
              value: context.l10n.adDurationDays(days),
            ),
          ],
          AppSpacing.sm.h,
          ValueListenableBuilder<DateTime?>(
            valueListenable: startDate,
            builder: (context, date, _) => QuickContainer(
              onTap: onPickStartDate,
              child: _TermRow(
                label: context.l10n.adStartDate,
                value: date?.readableDate ?? context.l10n.today,
                icon: Icons.calendar_today_outlined,
              ),
            ),
          ),
        ],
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
