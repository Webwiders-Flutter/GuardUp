import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/number.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/extensions/geo_point.extension.dart';
import '/core/services/launcher/app_launcher.service.dart';
import '/shared/models/geo_point.model.dart';
import '/shared/widgets/feedbacks/widgets/app_file_preview.dart';
import '/shared/widgets/sections/app_image.dart';
import '../../data/models/message.model.dart';
import '/shared/widgets/misc/user_avatar.dart';

/// Delivery state of a message the signed-in user sent.
enum ChatDelivery { sending, failed, sent, read }

/// A chat bubble: outgoing (with delivery state) or incoming (with avatar).
class ChatMessageWidget extends StatelessWidget {
  final MessageModel message;

  /// `null` for a message from the other party.
  final ChatDelivery? delivery;
  final String? peerImageUrl;
  final VoidCallback? onRetry;

  /// Offered in a menu on long press; `null` when it cannot be deleted.
  final VoidCallback? onDelete;
  final bool isDeleting;

  /// Source of an image or file message: the picked file, or else a link.
  final XFile? localAttachment;
  final String? attachmentUrl;

  const ChatMessageWidget({
    super.key,
    required this.message,
    this.delivery,
    this.peerImageUrl,
    this.onRetry,
    this.onDelete,
    this.isDeleting = false,
    this.localAttachment,
    this.attachmentUrl,
  });

  bool get _isMine => delivery != null;

  Future<void> _showMenu(BuildContext context, Offset position) async {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final delete = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromRect(
        overlay.globalToLocal(position) & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: true,
          child: Row(
            children: [
              Icon(
                Icons.delete_outline_rounded,
                size: AppSizes.iconSm,
                color: context.colors.error,
              ),
              AppSpacing.sm.w,
              Text(
                context.l10n.delete,
                style: context.textTheme.bodyMedium?.colour(
                  context.colors.error,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (delete ?? false) onDelete?.call();
  }

  Widget _image(BuildContext context) {
    final size = 60.wPercent(context);
    final file = localAttachment;
    final url = attachmentUrl;
    void view() => AppFilePreviewSheet.openInViewer<void>(
      context,
      // The extension tells the viewer it is an image.
      title: '${context.l10n.chatPhoto}.jpg',
      file: file,
      fileUrl: file == null ? url : null,
    );

    if (file != null) {
      return AppImage.xFile(
        xFile: file,
        width: size,
        height: size,
        borderRadius: AppRadius.md.toBorderRadius,
        onTap: view,
      );
    }
    if (url == null) {
      return SizedBox(
        width: size,
        height: size,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    return AppImage.network(
      imageUrl: url,
      cacheKey: message.attachmentUrl,
      width: size,
      height: size,
      borderRadius: AppRadius.md.toBorderRadius,
      onTap: view,
    );
  }

  /// A shared place: a map picture and its address. Tapping opens Google Maps.
  Widget _location(BuildContext context) {
    final point = GeoPoint(message.latitude ?? 0, message.longitude ?? 0);
    final width = 60.wPercent(context);
    final address = message.message;
    final color = context.colors.onSurface;

    // Shown while the map picture cannot load (e.g. Static Maps is not enabled
    // on the API key).
    final placeholder = QuickContainer(
      w: width,
      h: width * 0.6,
      radius: AppRadius.md,
      color: context.colors.surfaceContainerHigh,
      alignment: Alignment.center,
      child: Icon(
        Icons.location_on_rounded,
        size: AppSizes.iconXl,
        color: context.colors.primary,
      ),
    );

    return InkWell(
      onTap: () => AppLauncher.openGoogleMaps(point.latitude, point.longitude),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppImage.network(
            imageUrl: point.staticMapUrl(),
            cacheKey: 'map_${point.toHeaderValue()}',
            width: width,
            height: width * 0.6,
            borderRadius: AppRadius.md.toBorderRadius,
            errorWidget: placeholder,
          ),
          AppSpacing.xs.h,
          if (address != null && address.isNotEmpty)
            SizedBox(
              width: width,
              child: Text(
                address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.bodySmall?.colour(color),
              ),
            ),
          Text(
            context.l10n.chatOpenInMaps,
            style: context.textTheme.labelSmall?.semiBold().colour(color),
          ),
        ],
      ),
    );
  }

  /// A document: icon badge, filename, type label, and open indicator.
  Widget _file(BuildContext context) {
    final file = localAttachment;
    final url = attachmentUrl;
    final name = message.attachmentName ?? context.l10n.chatFile;
    final color = _isMine ? context.colors.onPrimary : context.colors.onSurface;
    final subColor = _isMine
        ? context.colors.onPrimary.withValues(alpha: 0.75)
        : context.colors.onSurfaceVariant;
    final badgeBg = _isMine
        ? context.colors.onPrimary.withValues(alpha: 0.16)
        : context.colors.primary.withValues(alpha: 0.12);
    final badgeIconColor = _isMine
        ? context.colors.onPrimary
        : context.colors.primary;
    final ready = file != null || url != null;

    final dotIndex = name.lastIndexOf('.');
    final ext = (dotIndex != -1 && dotIndex < name.length - 1)
        ? name.substring(dotIndex + 1).toUpperCase()
        : null;

    final icon = switch (ext) {
      'PDF' => Icons.picture_as_pdf_rounded,
      'DOC' || 'DOCX' || 'TXT' || 'RTF' => Icons.description_outlined,
      'XLS' || 'XLSX' || 'CSV' => Icons.table_chart_outlined,
      _ => Icons.insert_drive_file_outlined,
    };

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: ready
          ? () => AppFilePreviewSheet.show(
              context: context,
              title: name,
              file: file,
              fileUrl: file == null ? url : null,
            )
          : null,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          QuickContainer(
            color: badgeBg,
            radius: AppRadius.md,
            p: AppSpacing.sm,
            child: ready
                ? Icon(icon, color: badgeIconColor, size: AppSizes.iconMd)
                : SizedBox.square(
                    dimension: AppSizes.iconMd,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: badgeIconColor,
                    ),
                  ),
          ),
          AppSpacing.sm.w,
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodyMedium
                      ?.semiBold()
                      .colour(color)
                      .lineHeight(1.3),
                ),
                AppSpacing.xxs.h,
                Text(
                  ext ?? context.l10n.chatFile,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.labelSmall?.colour(subColor),
                ),
              ],
            ),
          ),
          if (ready) ...[
            AppSpacing.sm.w,
            Icon(
              Icons.open_in_new_rounded,
              size: AppSizes.iconSm,
              color: subColor,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bubble = QuickContainer(
      // A place is a card in a neutral colour, whoever sent it.
      color: _isMine && !message.messageType.isLocation
          ? context.colors.primary
          : context.colors.surfaceContainer,
      borderColor: _isMine && !message.messageType.isLocation
          ? null
          : context.colors.outlineVariant,
      radiusTL: AppRadius.lg,
      radiusTR: AppRadius.lg,
      radiusBL: _isMine ? AppRadius.lg : AppRadius.none,
      radiusBR: _isMine ? AppRadius.none : AppRadius.lg,
      maxW: 75.wPercent(context),
      p: message.messageType.isImage || message.messageType.isLocation
          ? AppSpacing.xs
          : AppSpacing.md,
      child: message.messageType.isImage
          ? _image(context)
          : message.messageType.isLocation
          ? _location(context)
          : message.messageType.isFile
          ? _file(context)
          : Text(
              message.message ?? '',
              style: context.textTheme.bodyMedium
                  ?.colour(
                    _isMine
                        ? context.colors.onPrimary
                        : context.colors.onSurface,
                  )
                  .lineHeight(1.4),
            ),
    );
    final time = Text(
      message.createdAt.chatTime,
      style: context.textTheme.labelSmall?.colour(
        context.colors.onSurfaceTertiary,
      ),
    );

    if (!_isMine) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          UserAvatar(imageUrl: peerImageUrl, size: AppSizes.avatarSm),
          AppSpacing.sm.w,
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [bubble, AppSpacing.xs.h, time],
            ),
          ),
        ],
      );
    }

    final failed = delivery == ChatDelivery.failed;
    return Align(
      alignment: Alignment.centerRight,
      child: GestureDetector(
        onTap: failed && !isDeleting ? onRetry : null,
        onLongPressStart: onDelete == null
            ? null
            : (details) => _showMenu(context, details.globalPosition),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            bubble,
            AppSpacing.xs.h,
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (failed)
                  Text(
                    context.l10n.chatNotSentTapToRetry,
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.error,
                    ),
                  )
                else
                  time,
                AppSpacing.xs.w,
                if (isDeleting)
                  const SizedBox.square(
                    dimension: AppSizes.iconXs,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(
                    switch (delivery!) {
                      ChatDelivery.sending => Icons.schedule_rounded,
                      ChatDelivery.failed => Icons.error_outline_rounded,
                      ChatDelivery.sent => Icons.done_rounded,
                      ChatDelivery.read => Icons.done_all_rounded,
                    },
                    size: AppSizes.iconXs,
                    color: switch (delivery!) {
                      ChatDelivery.failed => context.colors.error,
                      ChatDelivery.read => context.colors.success,
                      _ => context.colors.onSurfaceVariant,
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Pill separating the messages of different days.
class ChatDateChip extends StatelessWidget {
  final String dateText;

  const ChatDateChip({super.key, required this.dateText});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: QuickContainer(
        radius: AppRadius.full,
        color: context.colors.surfaceContainerHigh,
        borderColor: context.colors.outlineVariant,
        px: AppSpacing.md,
        py: AppSpacing.xs,
        child: Text(
          dateText,
          style: context.textTheme.labelSmall?.colour(
            context.colors.onSurfaceTertiary,
          ),
        ),
      ),
    );
  }
}
