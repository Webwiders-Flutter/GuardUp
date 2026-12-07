import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/extensions/user_document.extension.dart';
import '/features/auth/auth.dart';
import '/features/body_guard/data/enums/document_status.enum.dart';
import '/features/body_guard/data/models/body_guard.model.dart';
import '/features/documents/documents.dart';
import '/features/settings/bloc/admin_settings_cubit.dart';
import '/shared/models/record_owner.model.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/document_upload_card.dart';
import '/core/extensions/localization.extension.dart';

/// Tab content widget displaying verified bodyguard credentials from user_documents.
/// Existing documents are read-only (tap to preview), while un-uploaded documents
/// can be directly selected and uploaded in-place.
class BodyguardDocumentsWidget extends StatelessWidget {
  final BodyGuardModel? bodyguard;
  final VoidCallback? onDocumentsUpdated;

  const BodyguardDocumentsWidget({
    super.key,
    this.bodyguard,
    this.onDocumentsUpdated,
  });

  @override
  Widget build(BuildContext context) {
    final currentUserId = context.read<AuthBloc>().state.user?.id ?? '';

    final RecordOwner owner = (bodyguard != null && bodyguard!.id.isNotEmpty)
        ? ManagedBodyguardOwner(bodyguard!.id)
        : AccountOwner(currentUserId);

    return BlocProvider(
      create: (_) =>
          sl<DocumentsBloc>(param1: owner, param2: UserRole.guard)
            ..add(const DocumentsStarted()),
      child: _BodyguardDocumentsView(onDocumentsUpdated: onDocumentsUpdated),
    );
  }
}

class _BodyguardDocumentsView extends StatelessWidget {
  final VoidCallback? onDocumentsUpdated;

  const _BodyguardDocumentsView({this.onDocumentsUpdated});

  Future<void> _pickDocument(
    BuildContext context,
    DocumentTypeModel doc,
    DocumentsState state,
  ) => DocumentValidityPicker.pickAndPrompt(context, doc: doc, state: state);

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DocumentsBloc, DocumentsState>(
      listenWhen: (previous, current) =>
          previous.submitStatus != current.submitStatus,
      listener: (context, state) {
        if (state.submitStatus.isSuccess) {
          AppSnackbar.success(context.l10n.newDocumentsUploadedSuccessfully);
          onDocumentsUpdated?.call();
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
        if (state.loadStatus.isLoading) {
          return Center(
            child: Padding(
              padding: AppSpacing.xxl.allPadding,
              child: CircularProgressIndicator(color: context.colors.primary),
            ),
          );
        }

        final docTypes = state.types;
        if (docTypes.isEmpty) {
          return Center(
            child: Padding(
              padding: AppSpacing.xxl.allPadding,
              child: Text(
                context.l10n.noDocumentRequirementsFound,
                style: context.textTheme.bodyMedium?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
            ),
          );
        }

        final uploadedDocs = state.uploaded;
        final newDocs = state.picked;
        final isUploading = state.submitStatus.isLoading;

        final uploadedTypes = docTypes
            .where((d) => uploadedDocs.containsKey(d.docKey))
            .toList();

        final pendingTypes = docTypes
            .where((d) => !uploadedDocs.containsKey(d.docKey))
            .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Uploaded Documents Section
            if (uploadedTypes.isNotEmpty) ...[
              Text(
                context.l10n.uploadedDocuments,
                style: context.textTheme.titleSmall?.semiBold().colour(
                  context.colors.onSurface,
                ),
              ),
              AppSpacing.xxs.h,
              Text(
                context.l10n.reviewStatusOfYourSubmittedCredentials,
                style: context.textTheme.bodySmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
              AppSpacing.md.h,
              ...uploadedTypes.map((doc) {
                final key = doc.docKey;
                final pickedDoc = newDocs[key];
                final localFile = pickedDoc?.file;
                final remote = uploadedDocs[key]!;
                final status = remote.status;
                final remindDays = context.select<AdminSettingsCubit, int>(
                  (c) => c.settings.remindExpiryBefore,
                );
                final isExpiringOrExpired = remote.isExpiringOrExpired(
                  remindBeforeDays: remindDays,
                );
                final canResubmit = remote.canResubmit(
                  remindBeforeDays: remindDays,
                );
                final rejectionReason = remote.rejectionReason;
                final wasRejected =
                    status == DocumentStatus.rejected ||
                    status == DocumentStatus.resubmitRejected;
                final isResubmitted =
                    ((wasRejected ||
                            isExpiringOrExpired ||
                            status == DocumentStatus.resubmitted) &&
                        localFile != null) ||
                    (status == DocumentStatus.pending &&
                        rejectionReason != null &&
                        rejectionReason.isNotEmpty) ||
                    status == DocumentStatus.resubmitted;

                return Padding(
                  padding: AppSpacing.md.bPadding,
                  child: DocumentUploadCard(
                    key: ValueKey('view_$key'),
                    title: doc.name,
                    description: doc.description,
                    icon: Icon(
                      doc.icon,
                      color: context.colors.primary,
                      size: AppSizes.iconLg,
                    ),
                    isRequired: doc.isRequired,
                    isReadOnly: !canResubmit,
                    showResubmit: isExpiringOrExpired,
                    initialUrl: localFile == null ? remote.fileUrl : null,
                    selectedFilePath: localFile?.path,
                    fileName: localFile != null
                        ? localFile.name
                        : remote.fileName,
                    status: localFile != null
                        ? ((status == DocumentStatus.approved ||
                                  status == DocumentStatus.resubmitted ||
                                  status == DocumentStatus.resubmitRejected)
                              ? DocumentStatus.resubmitted
                              : DocumentStatus.pending)
                        : status,
                    isResubmitted: isResubmitted,
                    statusLabel: isResubmitted ? 'Resubmitted' : null,
                    expiryDate: pickedDoc?.validTill ?? remote.validTill,
                    isLifetime: pickedDoc?.isLifetime ?? remote.isLifetime,
                    rejectionReason: (isResubmitted || localFile != null)
                        ? null
                        : rejectionReason,
                    onPick: !canResubmit
                        ? null
                        : () => _pickDocument(context, doc, state),
                  ),
                );
              }),
              AppSpacing.lg.h,
            ],

            // 2. Additional / Un-uploaded Documents Section
            if (pendingTypes.isNotEmpty) ...[
              Text(
                context.l10n.addNewDocuments,
                style: context.textTheme.titleSmall?.semiBold().colour(
                  context.colors.onSurface,
                ),
              ),
              AppSpacing.xxs.h,
              Text(
                context.l10n.uploadAnyOptionalOrPendingCredentials,
                style: context.textTheme.bodySmall?.colour(
                  context.colors.onSurfaceVariant,
                ),
              ),
              AppSpacing.md.h,
              ...pendingTypes.map((doc) {
                final key = doc.docKey;
                final pickedDoc = newDocs[key];
                final localFile = pickedDoc?.file;

                return Padding(
                  padding: AppSpacing.md.bPadding,
                  child: DocumentUploadCard(
                    key: ValueKey('upload_$key'),
                    title: doc.name,
                    description: doc.description,
                    icon: Icon(
                      doc.icon,
                      color: context.colors.primary,
                      size: AppSizes.iconLg,
                    ),
                    isRequired: doc.isRequired,
                    isOptional: !doc.isRequired,
                    isReadOnly: false,
                    selectedFilePath: localFile?.path,
                    expiryDate: pickedDoc?.validTill,
                    isLifetime: pickedDoc?.isLifetime ?? false,
                    onPick: () => _pickDocument(context, doc, state),
                  ),
                );
              }),
              AppSpacing.lg.h,
            ],

            // 3. Save Button when new documents are selected
            if (newDocs.isNotEmpty) ...[
              AppButton(
                text: context.l10n.uploadNewDocuments,
                isLoading: isUploading,
                onPressed: isUploading
                    ? null
                    : () => context.read<DocumentsBloc>().add(
                        const DocumentsSubmitted(submitApplication: false),
                      ),
              ),
              AppSpacing.xl.h,
            ],
          ],
        );
      },
    );
  }
}
