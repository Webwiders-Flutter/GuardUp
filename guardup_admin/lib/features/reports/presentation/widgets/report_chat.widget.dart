import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/file_object.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/string.extension.dart';
import '/core/extensions/textstyle_extension.dart';
import '/core/extensions/user_report.extension.dart';
import '/core/services/launcher/app_launcher.service.dart';

import 'package:url_launcher/url_launcher.dart';

import '/shared/widgets/feedbacks/widgets/app_file_viewer.dart';
import '/shared/widgets/sections/app_image.dart';
import '../../data/models/report_message.model.dart';
import '../../data/models/user_report.model.dart';
import '../../di/user_report.providers.dart';

/// Read-only chat messages: the reporter's on the right, everyone else's on
/// the left.
class ReportChat extends StatelessWidget {
  const ReportChat({super.key, required this.report, required this.messages});

  final UserReportModel report;

  /// Oldest first.
  final List<ReportMessageModel> messages;

  String _senderName(String senderId) {
    if (senderId == report.reporterId) {
      return '${report.reporter.reportName} (reporter)';
    }
    if (senderId == report.reportedUserId) {
      return '${report.reported.reportName} (reported)';
    }
    return 'Other participant';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: AppSpacing.sm,
      children: [
        for (final message in messages)
          _Bubble(
            message: message,
            senderName: _senderName(message.senderId),
            isReporter: message.senderId == report.reporterId,
            isReported: message.senderId == report.reportedUserId,
          ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.message,
    required this.senderName,
    required this.isReporter,
    required this.isReported,
  });

  final ReportMessageModel message;
  final String senderName;
  final bool isReporter;
  final bool isReported;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = message.message ?? '';
    final path = message.attachmentUrl;
    final sentAt = message.sentAt.toLocal();

    return Align(
      alignment: isReporter ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.8,
        child: QuickContainer(
          p: AppSpacing.md,
          radius: AppRadius.sm,
          color: isReported
              ? colors.error.withValues(alpha: 0.06)
              : colors.backgroundLight,
          border: Border.all(
            color: isReported
                ? colors.error.withValues(alpha: 0.25)
                : colors.borderLight,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xs,
            children: [
              Text(senderName, style: context.textTheme.bodySmall?.semiBold()),
              if (message.latitude != null && message.longitude != null)
                _SharedLocation(
                  latitude: message.latitude!,
                  longitude: message.longitude!,
                ),
              if (path != null)
                _ChatAttachment(path: path, name: message.attachmentName),
              if (text.isNotBlank)
                SelectableText(text, style: context.textTheme.bodyMedium),
              Text(
                '${sentAt.postDate} • ${sentAt.time12h}',
                style: context.textTheme.bodySmall?.colour(
                  colors.onSurfaceSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A place shared in the chat, with a link to Google Maps.
class _SharedLocation extends StatelessWidget {
  const _SharedLocation({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: () => AppLauncher.launchUrlString(
        'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
        mode: LaunchMode.externalApplication,
      ),
      icon: const Icon(Icons.location_on_outlined),
      label: Text(
        'Shared location (${latitude.toStringAsFixed(5)}, '
        '${longitude.toStringAsFixed(5)})',
      ),
    );
  }
}

/// An image, or a file shown as its name that opens in the viewer.
class _ChatAttachment extends ConsumerWidget {
  const _ChatAttachment({required this.path, this.name});

  final String path;
  final String? name;

  static const double _size = AppSpacing.xxxl * 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(chatImageUrlProvider(path))
        .when(
          loading: () => const SizedBox.square(
            dimension: _size,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => Text(
            'Attachment unavailable',
            style: context.textTheme.bodySmall?.colour(context.colors.error),
          ),
          data: (url) {
            final isImage = path.isImage;
            final title =
                name ??
                '${isImage ? 'Chat image' : 'Chat file'}.${path.split('.').last}';
            void open() => AppFileViewer.show(
              context: context,
              title: title,
              fileUrl: url,
            );

            if (!isImage) {
              return TextButton.icon(
                onPressed: open,
                icon: const Icon(Icons.insert_drive_file_outlined),
                label: Text(title, overflow: TextOverflow.ellipsis),
              );
            }
            return AppImage.network(
              imageUrl: url,
              width: _size,
              height: _size,
              borderRadius: AppRadius.smRadius,
              onTap: open,
            );
          },
        );
  }
}

/// Side panel with the booking's chat as it is now.
class ReportLiveChatPanel extends ConsumerWidget {
  const ReportLiveChatPanel({super.key, required this.report});

  final UserReportModel report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = liveChatMessagesProvider(report.bookingId!);

    return ListView(
      padding: AppSpacing.lg.allPadding,
      children: [
        ReportChatLoader(
          report: report,
          messages: ref.watch(provider),
          onRetry: () => ref.invalidate(provider),
          emptyText: 'This booking has no chat messages.',
        ),
      ],
    );
  }
}

/// Loading, error and empty states around a [ReportChat].
class ReportChatLoader extends StatelessWidget {
  const ReportChatLoader({
    super.key,
    required this.report,
    required this.messages,
    required this.onRetry,
    required this.emptyText,
  });

  final UserReportModel report;
  final AsyncValue<List<ReportMessageModel>> messages;
  final VoidCallback onRetry;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return messages.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Could not load the chat. Retry'),
      ),
      data: (items) => items.isEmpty
          ? Text(
              emptyText,
              style: context.textTheme.bodyMedium?.colour(
                context.colors.onSurfaceSecondary,
              ),
            )
          : ReportChat(report: report, messages: items),
    );
  }
}
