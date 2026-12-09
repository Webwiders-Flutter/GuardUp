import 'package:flutter/material.dart';
import 'package:quick_container/quick_container.dart';

import '/core/constants/app_radius.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/conversation.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/shared/widgets/sections/wrapper_card.dart';
import '../../data/enums/message_type.enum.dart';
import '../../data/models/conversation.model.dart';
import '/shared/widgets/misc/user_avatar.dart';

/// One row of the chat list: other party, booking, last message and unread count.
class ConversationCard extends StatelessWidget {
  final ConversationModel conversation;

  /// The signed-in user.
  final String userId;
  final VoidCallback? onTap;

  const ConversationCard({
    super.key,
    required this.conversation,
    required this.userId,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sentByMe = conversation.lastMessageSenderId == userId;
    final unread = conversation.unreadCountFor(userId);
    final sentAt = conversation.lastMessageAt?.toLocal();
    final bookingNumber = conversation.booking?.bookingNumber;
    final preview =
        conversation.lastMessage ??
        switch (conversation.lastMessageType) {
          MessageType.image => context.l10n.chatPhoto,
          MessageType.file => context.l10n.chatFile,
          MessageType.location => context.l10n.chatLocation,
          _ => '',
        };

    return WrapperCard(
      onTap: onTap,
      borderColor: context.colors.transparent,
      padding: AppSpacing.lg.allPadding,
      child: Row(
        children: [
          UserAvatar(
            imageUrl: conversation.peerImageUrl,
            size: AppSizes.avatarLg,
          ),
          AppSpacing.md.w,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        conversation.peerName ?? context.l10n.chatUnknownName,
                        style: context.textTheme.titleSmall?.bold(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (sentAt != null) ...[
                      AppSpacing.sm.w,
                      Text(
                        sentAt.isToday
                            ? sentAt.chatTime
                            : sentAt.isYesterday
                            ? context.l10n.yesterday
                            : sentAt.shortDate,
                        style: context.textTheme.labelSmall?.colour(
                          unread > 0
                              ? context.colors.primary
                              : context.colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
                if (bookingNumber != null) ...[
                  AppSpacing.xxs.h,
                  Text(
                    bookingNumber,
                    style: context.textTheme.labelSmall?.colour(
                      context.colors.primary,
                    ),
                  ),
                ],
                AppSpacing.xs.h,
                Row(
                  children: [
                    if (sentByMe) ...[
                      Icon(
                        Icons.done_all_rounded,
                        size: AppSizes.iconSm,
                        color: conversation.isLastMessageReadByPeer(userId)
                            ? context.colors.success
                            : context.colors.onSurfaceVariant,
                      ),
                      AppSpacing.xs.w,
                    ],
                    Expanded(
                      child: Text(
                        preview,
                        style: context.textTheme.bodySmall?.colour(
                          context.colors.onSurfaceTertiary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (unread > 0) ...[
                      AppSpacing.sm.w,
                      QuickContainer(
                        radius: AppRadius.full,
                        color: context.colors.primary,
                        px: AppSpacing.ssm,
                        py: AppSpacing.xxs,
                        child: Text(
                          unread > 99 ? '99+' : '$unread',
                          style: context.textTheme.labelSmall?.bold().colour(
                            context.colors.onPrimary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
