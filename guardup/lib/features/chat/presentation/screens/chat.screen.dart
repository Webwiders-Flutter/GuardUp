import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '/core/constants/app_constants.dart';
import '/core/constants/app_sizes.dart';
import '/core/constants/app_spacing.dart';
import '/core/di/injection_container.dart';
import '/core/error/api_exception.dart';
import '/core/extensions/api_error.extension.dart';
import '/core/extensions/context.extension.dart';
import '/core/extensions/conversation.extension.dart';
import '/core/extensions/datetime.extension.dart';
import '/core/extensions/localization.extension.dart';
import '/core/extensions/spacing.extension.dart';
import '/core/extensions/textstyle.extension.dart';
import '/core/state/api_state.dart';
import '/features/auth/auth.dart';
import '/features/blocking/bloc/user_block/user_block_cubit.dart';
import '/features/booking/data/models/booking.model.dart';
import '/features/booking/presentation/screens/booking_detail.screen.dart';
import '/features/booking/presentation/widgets/booking_summary_list.widget.dart';
import '/features/reports/presentation/widgets/report_user_sheet.dart';
import '/shared/widgets/buttons/app_button.dart';
import '/shared/widgets/feedbacks/widgets/app_popup.dart';
import '/shared/widgets/feedbacks/widgets/app_snackbar.dart';
import '/shared/widgets/inputs/app_address_picker_sheet.dart';
import '/shared/widgets/inputs/app_media_picker_sheet.dart';
import '/shared/widgets/sections/app_appbar.dart';
import '/shared/widgets/state/app_state_view.dart';
import '../../bloc/chat/chat_cubit.dart';
import '../../data/enums/conversation_reference_type.enum.dart';
import '../../data/models/chat_args.model.dart';
import '../../data/models/conversation.model.dart';
import '../../data/models/message.model.dart';
import '/shared/widgets/misc/user_avatar.dart';
import '../widgets/chat_input_bar.widget.dart';
import '../widgets/chat_message.widget.dart';

/// One chat between the signed-in user and the other party.
class ChatScreen extends StatelessWidget {
  static const route = '/chat-detail';

  final ChatArgs args;

  const ChatScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    final userId = context.read<AuthBloc>().state.user?.id ?? '';
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<ChatCubit>(param1: userId)..open(args)),
        BlocProvider(create: (_) => sl<UserBlockCubit>(param1: userId)),
      ],
      child: ChatView(args: args, userId: userId),
    );
  }
}

/// The chat UI, driven by the [ChatCubit] and [UserBlockCubit] above it.
class ChatView extends StatelessWidget {
  const ChatView({super.key, required this.args, required this.userId});

  final ChatArgs args;
  final String userId;

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        _errorListener((state) => state.sendStatus),
        _errorListener((state) => state.deleteStatus),
        // The other account is known once the conversation has loaded.
        BlocListener<ChatCubit, ChatState>(
          listenWhen: (p, c) =>
              p.conversation.dataOrNull?.id != c.conversation.dataOrNull?.id,
          listener: (context, state) {
            final conversation = state.conversation.dataOrNull;
            if (conversation == null) return;
            context.read<UserBlockCubit>().open(conversation.peerIdFor(userId));
          },
        ),
        // Blocking changes whether the chat is open, for both sides.
        BlocListener<UserBlockCubit, UserBlockState>(
          listenWhen: (p, c) =>
              p.blocks.isSuccess && c.blocks.isSuccess && p.blocks != c.blocks,
          listener: (context, _) =>
              context.read<ChatCubit>().refreshConversation(),
        ),
        BlocListener<UserBlockCubit, UserBlockState>(
          listenWhen: (p, c) => p.action != c.action && c.action.isFailure,
          listener: (context, state) =>
              AppSnackbar.error(context.apiErrorText(state.action.errorOrNull)),
        ),
      ],
      child: BlocBuilder<ChatCubit, ChatState>(
        builder: (context, state) {
          final conversation = state.conversation.dataOrNull;
          return Scaffold(
            backgroundColor: context.colors.transparent,
            appBar: AppAppBar.transparent(
              showBackIcon: true,
              alignTitle: AlignTitle.left,
              height: AppSizes.avatarXl,
              titleWidget: conversation == null
                  ? null
                  : GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openReference(context, conversation),
                      child: _ChatTitle(conversation: conversation),
                    ),
              actions: [if (conversation != null) _menu(context, conversation)],
            ),
            body: SafeArea(top: false, child: _body(context, state)),
          );
        },
      ),
    );
  }

  /// Shows a snackbar each time the action behind [status] fails.
  BlocListener<ChatCubit, ChatState> _errorListener(
    ApiState<void> Function(ChatState state) status,
  ) => BlocListener<ChatCubit, ChatState>(
    listenWhen: (p, c) => status(p) != status(c) && status(c).isFailure,
    listener: (context, state) =>
        AppSnackbar.error(context.apiErrorText(status(state).errorOrNull)),
  );

  Widget _menu(BuildContext context, ConversationModel conversation) {
    return BlocBuilder<UserBlockCubit, UserBlockState>(
      builder: (context, block) {
        if (block.action.isLoading) {
          return Padding(
            padding: AppSpacing.md.allPadding,
            child: const SizedBox.square(
              dimension: AppSizes.iconSm,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        final cubit = context.read<UserBlockCubit>();
        return PopupMenuButton<void>(
          icon: const Icon(Icons.more_vert_rounded),
          onOpened: () {
            if (block.blocks.isFailure) cubit.load();
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              onTap: () => _report(context, conversation),
              child: Text(context.l10n.report),
            ),
            PopupMenuItem(
              // Unknown until the blocks have loaded.
              enabled: block.blocks.isSuccess,
              onTap: () => block.isBlockedByMe
                  ? cubit.unblock()
                  : _confirmBlock(context, conversation),
              child: Text(
                block.isBlockedByMe ? context.l10n.unblock : context.l10n.block,
              ),
            ),
          ],
        );
      },
    );
  }

  /// Asks before blocking, listing the pending bookings it will reject.
  Future<void> _confirmBlock(
    BuildContext context,
    ConversationModel conversation,
  ) async {
    final cubit = context.read<UserBlockCubit>();
    final List<BookingModel> pending;
    try {
      pending = await cubit.getPendingBookings();
    } on ApiException catch (e) {
      if (context.mounted) AppSnackbar.error(context.apiErrorText(e));
      return;
    }
    if (!context.mounted) return;

    final result = await AppPopup.show(
      context: context,
      title: context.l10n.blockUserTitle(
        conversation.peerName ?? context.l10n.chatUnknownName,
      ),
      message: pending.isEmpty
          ? context.l10n.blockUserMessage
          : context.l10n.blockUserPendingMessage,
      icon: pending.isEmpty ? Icons.block_rounded : Icons.warning_amber_rounded,
      variant: PopupVariant.danger,
      extraContent: pending.isEmpty
          ? null
          : BookingSummaryList(
              bookings: pending,
              titleOf: (booking) => booking.bookingNumber,
              slotsOf: (booking) => booking.slots ?? const [],
            ),
    );
    if (result?.action == PopupAction.confirm && !cubit.isClosed) {
      await cubit.block();
    }
  }

  void _report(BuildContext context, ConversationModel conversation) {
    switch (conversation.referenceType) {
      case ConversationReferenceType.booking:
        ReportUserSheet.show(
          context,
          reporterId: userId,
          reportedUserId: conversation.peerIdFor(userId),
          reportedName: conversation.peerName ?? context.l10n.chatUnknownName,
          bookingId: conversation.referenceId,
        );
    }
  }

  /// Opens what the chat is about.
  void _openReference(BuildContext context, ConversationModel conversation) {
    switch (conversation.referenceType) {
      case ConversationReferenceType.booking:
        context.push(BookingDetailScreen.routeFor(conversation.referenceId));
    }
  }

  Future<void> _attach(BuildContext context) async {
    final cubit = context.read<ChatCubit>();
    var wantsLocation = false;
    final file = await AppMediaPickerSheet.show(
      context: context,
      allowFile: true,
      onLocation: () => wantsLocation = true,
      allowedFileExtensions: AppConstants.chatFileExtensions,
      imageQuality: AppConstants.chatImageQuality,
      maxWidth: AppConstants.chatImageMaxWidth,
    );
    if (wantsLocation) {
      if (context.mounted) await _shareLocation(context);
      return;
    }
    if (file == null || cubit.isClosed) return;
    if (await file.length() > AppConstants.chatFileMaxBytes) {
      if (context.mounted) AppSnackbar.error(context.l10n.chatFileTooLarge);
      return;
    }
    await cubit.sendAttachment(file);
  }

  /// Picks a place with the sheet used for booking addresses; choosing one
  /// sends it.
  Future<void> _shareLocation(BuildContext context) async {
    final cubit = context.read<ChatCubit>();
    final place = await AppAddressPickerSheet.show(context);
    final latitude = place?.latitude;
    final longitude = place?.longitude;
    if (place == null || latitude == null || longitude == null) return;
    if (!cubit.isClosed) {
      await cubit.sendLocation(
        latitude: latitude,
        longitude: longitude,
        address: place.description,
      );
    }
  }

  Widget _body(BuildContext context, ChatState state) {
    final conversation = state.conversation.dataOrNull;
    if (conversation == null) {
      if (!state.conversation.isFailure) return const AppStateView.loading();
      final error = state.conversation.errorOrNull;
      // The database refuses to start a chat for a closed booking.
      final isClosed =
          error is ApiException && error.type == ApiErrorType.forbidden;
      return AppStateView(
        type: AppViewType.error,
        message: isClosed
            ? context.l10n.chatClosedMessage
            : context.apiErrorText(error),
        onAction: isClosed ? null : () => context.read<ChatCubit>().open(args),
      );
    }

    return Column(
      children: [
        Expanded(
          child: _MessageList(
            state: state,
            conversation: conversation,
            userId: userId,
          ),
        ),
        BlocBuilder<UserBlockCubit, UserBlockState>(
          builder: (context, block) {
            final name = conversation.peerName ?? context.l10n.chatUnknownName;
            if (block.isBlockedByMe) {
              return _ChatNotice(context.l10n.chatYouBlocked(name));
            }
            if (block.hasBlockedMe) {
              return _ChatNotice(context.l10n.chatBlockedYou(name));
            }
            if (!state.canSend) {
              return _ChatNotice(context.l10n.chatReadOnlyNotice);
            }
            return ChatInputBar(
              onSend: context.read<ChatCubit>().send,
              onAttach: () => _attach(context),
            );
          },
        ),
      ],
    );
  }
}

/// Shown in place of the input when messages cannot be sent.
class _ChatNotice extends StatelessWidget {
  const _ChatNotice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: context.horizontalEdgeInsets + AppSpacing.md.yPadding,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: context.textTheme.bodySmall?.colour(
          context.colors.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _ChatTitle extends StatelessWidget {
  const _ChatTitle({required this.conversation});

  final ConversationModel conversation;

  @override
  Widget build(BuildContext context) {
    final bookingNumber = conversation.booking?.bookingNumber;
    return Row(
      children: [
        UserAvatar(
          imageUrl: conversation.peerImageUrl,
          size: AppSizes.avatarMd,
        ),
        AppSpacing.sm.w,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                conversation.peerName ?? context.l10n.chatUnknownName,
                style: context.textTheme.titleSmall?.bold(),
                overflow: TextOverflow.ellipsis,
              ),
              if (bookingNumber != null)
                Text(
                  bookingNumber,
                  style: context.textTheme.labelSmall?.colour(
                    context.colors.primary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({
    required this.state,
    required this.conversation,
    required this.userId,
  });

  final ChatState state;
  final ConversationModel conversation;
  final String userId;

  ChatDelivery? _delivery(MessageModel message) {
    if (message.senderId != userId) return null;
    if (state.sendingIds.contains(message.id)) return ChatDelivery.sending;
    if (state.failedIds.contains(message.id)) return ChatDelivery.failed;
    return conversation.isReadByPeer(message, userId)
        ? ChatDelivery.read
        : ChatDelivery.sent;
  }

  Future<void> _confirmDelete(BuildContext context, String messageId) async {
    final cubit = context.read<ChatCubit>();
    final result = await AppPopup.showDeleteConfirmation(
      context,
      deleteItemName: context.l10n.chatMessageItem,
    );
    if (result?.action == PopupAction.confirm && !cubit.isClosed) {
      await cubit.delete(messageId);
    }
  }

  String _dayLabel(BuildContext context, DateTime date) {
    final local = date.toLocal();
    if (local.isToday) return context.l10n.today;
    if (local.isYesterday) return context.l10n.yesterday;
    return local.readableDate;
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ChatCubit>();
    final messages = state.messages;

    if (messages.isEmpty) {
      if (state.history.isFailure) {
        return AppStateView(
          type: AppViewType.error,
          message: context.apiErrorText(state.history.errorOrNull),
          onAction: cubit.loadHistory,
        );
      }
      if (!state.history.isSuccess) return const AppStateView.loading();
      return Center(
        child: Text(
          context.l10n.chatNoMessagesYet,
          style: context.textTheme.bodyMedium?.colour(
            context.colors.onSurfaceVariant,
          ),
        ),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        // The list is reversed: its far end holds the oldest messages. After a
        // failure only the retry button loads again.
        if (notification.metrics.extentAfter < AppSizes.avatarColossal * 2 &&
            !state.olderStatus.isFailure) {
          cubit.loadOlder();
        }
        return false;
      },
      child: ListView.builder(
        reverse: true,
        padding: context.horizontalEdgeInsets + AppSpacing.sm.yPadding,
        // One extra row at the top for older-message progress.
        itemCount: messages.length + 1,
        itemBuilder: (itemContext, index) {
          if (index == messages.length) {
            if (state.olderStatus.isFailure) {
              return AppButton(
                text: context.l10n.retry,
                type: ButtonType.text,
                onPressed: cubit.loadOlder,
              );
            }
            if (!state.hasMore) return const SizedBox.shrink();
            return Padding(
              padding: AppSpacing.md.allPadding,
              child: const Center(child: CircularProgressIndicator()),
            );
          }

          final message = messages[index];
          final startsDay =
              index == messages.length - 1 ||
              !messages[index + 1].createdAt.isSameDay(message.createdAt);
          return Padding(
            key: ValueKey(message.id),
            padding: AppSpacing.md.bPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (startsDay) ...[
                  ChatDateChip(dateText: _dayLabel(context, message.createdAt)),
                  AppSpacing.md.h,
                ],
                ChatMessageWidget(
                  message: message,
                  delivery: _delivery(message),
                  peerImageUrl: conversation.peerImageUrl,
                  onRetry: () => cubit.retry(message.id),
                  // The list's context outlives the row while the popup is up.
                  onDelete: state.canDelete(message, userId)
                      ? () => _confirmDelete(context, message.id)
                      : null,
                  isDeleting: state.deletingIds.contains(message.id),
                  localAttachment: state.localAttachments[message.id],
                  attachmentUrl: state.attachmentUrls[message.attachmentUrl],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
