import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/extensions/user_document.extension.dart';
import '/features/settings/bloc/admin_settings_cubit.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_dialog.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_media_picker_sheet.dart';
import '../../bloc/documents_bloc.dart';
import '../../data/models/document_type.model.dart';

/// Prompts the user to select an expiry date or lifetime validity after
/// choosing a document file, and dispatches [DocumentPicked] to [DocumentsBloc].
abstract final class DocumentValidityPicker {
  /// Picks a file for [doc], prompts for its validity (expiry date or
  /// lifetime), and dispatches [DocumentPicked] if confirmed.
  static Future<void> pickAndPrompt(
    BuildContext context, {
    required DocumentTypeModel doc,
    required DocumentsState state,
  }) async {
    final remoteDoc = state.uploaded[doc.docKey];
    final remindDays = context
        .read<AdminSettingsCubit>()
        .settings
        .remindExpiryBefore;
    if (remoteDoc != null &&
        !remoteDoc.canResubmit(remindBeforeDays: remindDays)) {
      AppSnackbar.info(context.l10n.thisDocumentIsAlreadyVerifiedAnd);
      return;
    }

    final picked = await AppMediaPickerSheet.show(
      context: context,
      allowCrop: doc.allowCrop,
      allowFile: doc.allowFile,
    );

    if (picked == null || !context.mounted) return;

    final existingPicked = state.picked[doc.docKey];
    final validity = await show(
      context,
      documentName: doc.name,
      initialValidTill: existingPicked?.validTill ?? remoteDoc?.validTill,
      initialIsLifetime:
          existingPicked?.isLifetime ?? remoteDoc?.isLifetime ?? false,
    );

    if (validity == null || !context.mounted) return;

    context.read<DocumentsBloc>().add(
      DocumentPicked(
        doc.docKey,
        picked,
        validTill: validity.validTill,
        isLifetime: validity.isLifetime,
      ),
    );
  }

  /// Opens a modal dialog prompting for either an expiry date or lifetime
  /// validity for [documentName]. Returns `null` if cancelled.
  static Future<({DateTime? validTill, bool isLifetime})?> show(
    BuildContext context, {
    required String documentName,
    DateTime? initialValidTill,
    bool initialIsLifetime = false,
  }) async {
    final isLifetimeNotifier = ValueNotifier<bool>(initialIsLifetime);
    final validTillNotifier = ValueNotifier<DateTime?>(initialValidTill);
    final errorNotifier = ValueNotifier<String?>(null);

    try {
      return await AppDialogs.showRaw<({DateTime? validTill, bool isLifetime})>(
        context: context,
        barrierDismissible: true,
        barrierColor: context.colors.surfaceDim.withValues(alpha: 0.45),
        child: Builder(
          builder: (dialogContext) => Dialog(
            backgroundColor: context.colors.transparent,
            surfaceTintColor: context.colors.transparent,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.lg,
            ),
            child: QuickContainer(
              maxW: 440,
              p: AppSpacing.xl,
              radius: AppRadius.xl,
              color: context.colors.surface,
              borderColor: context.colors.outlineVariant,
              borderWidth: 1,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      QuickContainer(
                        w: 40,
                        h: 40,
                        radius: AppRadius.md,
                        color: context.colors.primary.withValues(alpha: 0.12),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.event_available_rounded,
                          size: AppSizes.iconMd,
                          color: context.colors.primary,
                        ),
                      ),
                      AppSpacing.smd.w,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Document Validity',
                              style: context.textTheme.titleMedium?.bold(),
                            ),
                            if (documentName.isNotEmpty) ...[
                              AppSpacing.xxs.h,
                              Text(
                                documentName,
                                style: context.textTheme.bodySmall?.colour(
                                  context.colors.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.lg.h,
                  ValueListenableBuilder<bool>(
                    valueListenable: isLifetimeNotifier,
                    builder: (context, isLifetime, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          QuickContainer(
                            px: AppSpacing.md,
                            py: AppSpacing.sm,
                            radius: AppRadius.md,
                            color: context.colors.surfaceContainer,
                            borderColor: isLifetime
                                ? context.colors.primary
                                : context.colors.outlineVariant,
                            borderWidth: 1,
                            onTap: () {
                              isLifetimeNotifier.value = !isLifetime;
                              errorNotifier.value = null;
                            },
                            child: Row(
                              children: [
                                Checkbox(
                                  value: isLifetime,
                                  activeColor: context.colors.primary,
                                  onChanged: (val) {
                                    isLifetimeNotifier.value = val ?? false;
                                    errorNotifier.value = null;
                                  },
                                ),
                                AppSpacing.xs.w,
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Lifetime Valid',
                                        style: context.textTheme.bodyMedium
                                            ?.semiBold(),
                                      ),
                                      Text(
                                        'This document does not expire',
                                        style: context.textTheme.labelSmall
                                            ?.colour(
                                              context.colors.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!isLifetime) ...[
                            AppSpacing.md.h,
                            ValueListenableBuilder<DateTime?>(
                              valueListenable: validTillNotifier,
                              builder: (context, validTill, _) {
                                return QuickContainer(
                                  px: AppSpacing.md,
                                  py: AppSpacing.smd,
                                  radius: AppRadius.md,
                                  color: context.colors.surfaceContainer,
                                  borderColor: validTill != null
                                      ? context.colors.primary
                                      : context.colors.outlineVariant,
                                  borderWidth: 1,
                                  onTap: () async {
                                    final now = DateTime.now();
                                    final today = DateTime(
                                      now.year,
                                      now.month,
                                      now.day,
                                    );
                                    final initial =
                                        validTill != null &&
                                            !validTill.isBefore(today)
                                        ? validTill
                                        : today.add(const Duration(days: 365));
                                    final pickedDate = await showDatePicker(
                                      context: dialogContext,
                                      initialDate: initial,
                                      firstDate: today,
                                      lastDate: DateTime(2100, 12, 31),
                                    );
                                    if (pickedDate != null) {
                                      validTillNotifier.value = pickedDate;
                                      errorNotifier.value = null;
                                    }
                                  },
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.calendar_today_outlined,
                                        size: AppSizes.iconSm,
                                        color: context.colors.primary,
                                      ),
                                      AppSpacing.sm.w,
                                      Expanded(
                                        child: Text(
                                          validTill != null
                                              ? 'Expires ${validTill.readableDate}'
                                              : 'Select expiry date',
                                          style: context.textTheme.bodyMedium
                                              ?.colour(
                                                validTill != null
                                                    ? context.colors.onSurface
                                                    : context
                                                          .colors
                                                          .onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: AppSizes.iconSm,
                                        color: context.colors.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  ValueListenableBuilder<String?>(
                    valueListenable: errorNotifier,
                    builder: (context, error, _) {
                      if (error == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Text(
                          error,
                          style: context.textTheme.labelSmall?.colour(
                            context.colors.error,
                          ),
                        ),
                      );
                    },
                  ),
                  AppSpacing.xl.h,
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          text: context.l10n.cancel,
                          type: ButtonType.secondaryOff,
                          border: BorderSide(color: context.colors.outline),
                          onPressed: () =>
                              Navigator.of(dialogContext).pop(null),
                        ),
                      ),
                      AppSpacing.md.w,
                      Expanded(
                        child: AppButton(
                          text: context.l10n.confirm,
                          type: ButtonType.primary,
                          onPressed: () {
                            final isLifetime = isLifetimeNotifier.value;
                            final validTill = validTillNotifier.value;
                            if (!isLifetime && validTill == null) {
                              errorNotifier.value = 'Please select an expiry date or check Lifetime Valid.';
                              return;
                            }
                            Navigator.of(dialogContext).pop((
                              validTill: isLifetime ? null : validTill,
                              isLifetime: isLifetime,
                            ));
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } finally {
      isLifetimeNotifier.dispose();
      validTillNotifier.dispose();
      errorNotifier.dispose();
    }
  }
}
