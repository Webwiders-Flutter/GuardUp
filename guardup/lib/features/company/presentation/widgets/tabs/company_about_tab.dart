import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/features/documents/data/models/user_document.model.dart';
import '/shared/widgets/inputs/document_upload_card.dart';
import '/shared/widgets/misc/app_expandable_text.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../../data/models/company.model.dart';
import '/core/extensions/localization.extension.dart';

/// Tab content rendering company biography, membership tenure, and verified business documentation.
class CompanyAboutTab extends StatelessWidget {
  final CompanyModel? company;

  const CompanyAboutTab({super.key, this.company});

  @override
  Widget build(BuildContext context) {
    final joinedDateText = company?.createdAt != null
        ? 'Joined ${DateFormat('dd MMM , yyyy').format(company!.createdAt!)}'
        : context.l10n.joinedRecently;

    final bioText = company?.bio?.trim().isNotEmpty == true
        ? company!.bio!
        : '';

    final address = company?.address?.trim() ?? '';

    final docs = company?.documents;

    return SingleChildScrollView(
      padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // -------------------------------------------------------------------
          // 1. Membership / Joined Date Banner
          // -------------------------------------------------------------------
          WrapperCard(
            padding: AppSpacing.lg.allPadding,
            borderWidth: 0,
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: AppSizes.iconSm,
                  color: context.colors.primary,
                ),
                AppSpacing.md.w,
                Text(
                  joinedDateText,
                  style: context.textTheme.bodyMedium?.semiBold(),
                ),
              ],
            ),
          ),
          if (address.isNotEmpty) ...[
            AppSpacing.md.h,
            WrapperCard(
              padding: AppSpacing.lg.allPadding,
              borderWidth: 0,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: AppSizes.iconSm,
                    color: context.colors.primary,
                  ),
                  AppSpacing.md.w,
                  Expanded(
                    child: Text(
                      address,
                      style: context.textTheme.bodyMedium?.semiBold(),
                    ),
                  ),
                ],
              ),
            ),
          ],
          AppSpacing.lg.h,

          // -------------------------------------------------------------------
          // 2. Company Biography Paragraph
          // -------------------------------------------------------------------
          if (bioText.isNotEmpty) ...[
            AppExpandableText(
              text: bioText,
              maxLines: 4,
              style: context.textTheme.bodySmall
                  ?.lineHeight(1.5)
                  .colour(context.colors.onSurfaceVariant),
            ),
            AppSpacing.xxxl.h,
          ],

          if (docs == null)
            SizedBox.shrink()
          else if (docs.isEmpty)
            Padding(
              padding: AppSpacing.lg.yPadding,
              child: Center(
                child: Text(
                  context.l10n.noVerifiedDocumentsAvailable,
                  style: context.textTheme.bodyMedium?.colour(
                    context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else ...[
            // -------------------------------------------------------------------
            // 3. Verified Documentation Section Header
            // -------------------------------------------------------------------
            Text(
              context.l10n.verifiedDoc,
              style: context.textTheme.labelMedium
                  ?.bold()
                  .copyWith(letterSpacing: 1.2)
                  .colour(context.colors.onSurfaceVariant),
            ),
            AppSpacing.md.h,

            // -------------------------------------------------------------------
            // 4. Read-Only Document Upload Cards
            // -------------------------------------------------------------------
            for (int i = 0; i < docs.length; i++) ...[
              _buildDocumentCard(context: context, doc: docs[i]),
              if (i < docs.length - 1) AppSpacing.md.h,
            ],
          ],
          AppSpacing.xl.h,
        ],
      ),
    );
  }

  Widget _buildDocumentCard({
    required BuildContext context,
    required UserDocumentModel doc,
  }) {
    final title =
        doc.resolvedDocumentName ??
        doc.fileName ??
        context.l10n.verifiedDocument;
    final iconData = doc.documentType?.icon ?? Icons.description_outlined;

    return DocumentUploadCard(
      title: title,
      isReadOnly: true,
      showPreview: false,
      status: doc.status,
      // expiryDate: doc.validTill,
      // isLifetime: doc.isLifetime,
      initialUrl: doc.fileUrl,
      fileName: doc.fileName,
      icon: Icon(
        iconData,
        color: context.colors.primary,
        size: AppSizes.iconLg,
      ),
    );
  }
}
