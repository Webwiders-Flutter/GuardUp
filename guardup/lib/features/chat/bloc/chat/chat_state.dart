import 'package:equatable/equatable.dart';
import 'package:image_picker/image_picker.dart';

import '/core/state/api_state.dart';
import '../../data/models/conversation.model.dart';
import '../../data/models/message.model.dart';

/// State of one open chat.
class ChatState extends Equatable {
  const ChatState({
    this.conversation = const ApiState.initial(),
    this.history = const ApiState.initial(),
    this.olderStatus = const ApiState.initial(),
    this.sendStatus = const ApiState.initial(),
    this.deleteStatus = const ApiState.initial(),
    this.messages = const [],
    this.hasMore = false,
    this.sendingIds = const {},
    this.failedIds = const {},
    this.deletingIds = const {},
    this.localAttachments = const {},
    this.attachmentUrls = const {},
  });

  final ApiState<ConversationModel> conversation;

  /// First load of the messages.
  final ApiState<void> history;

  /// Loading of older messages.
  final ApiState<void> olderStatus;

  /// Result of the last send attempt, for one-off error messages.
  final ApiState<void> sendStatus;

  /// Result of the last delete, for one-off error messages.
  final ApiState<void> deleteStatus;

  /// Newest first. Messages not saved yet come before the saved ones.
  final List<MessageModel> messages;
  final bool hasMore;
  final Set<String> sendingIds;
  final Set<String> failedIds;
  final Set<String> deletingIds;

  /// Images and files picked on this device, by message id.
  final Map<String, XFile> localAttachments;

  /// Temporary links to the other attachments, by `attachment_url` path.
  final Map<String, String> attachmentUrls;

  /// Sending is allowed only once the conversation is known to be open.
  bool get canSend => conversation.dataOrNull?.isReadOnly == false;

  /// Own messages can be deleted while the chat is open. One that failed to
  /// send can always be discarded.
  bool canDelete(MessageModel message, String userId) =>
      message.senderId == userId &&
      !sendingIds.contains(message.id) &&
      !deletingIds.contains(message.id) &&
      (canSend || failedIds.contains(message.id));

  ChatState copyWith({
    ApiState<ConversationModel>? conversation,
    ApiState<void>? history,
    ApiState<void>? olderStatus,
    ApiState<void>? sendStatus,
    ApiState<void>? deleteStatus,
    List<MessageModel>? messages,
    bool? hasMore,
    Set<String>? sendingIds,
    Set<String>? failedIds,
    Set<String>? deletingIds,
    Map<String, XFile>? localAttachments,
    Map<String, String>? attachmentUrls,
  }) => ChatState(
    conversation: conversation ?? this.conversation,
    history: history ?? this.history,
    olderStatus: olderStatus ?? this.olderStatus,
    sendStatus: sendStatus ?? this.sendStatus,
    deleteStatus: deleteStatus ?? this.deleteStatus,
    messages: messages ?? this.messages,
    hasMore: hasMore ?? this.hasMore,
    sendingIds: sendingIds ?? this.sendingIds,
    failedIds: failedIds ?? this.failedIds,
    deletingIds: deletingIds ?? this.deletingIds,
    localAttachments: localAttachments ?? this.localAttachments,
    attachmentUrls: attachmentUrls ?? this.attachmentUrls,
  );

  @override
  List<Object?> get props => [
    conversation,
    history,
    olderStatus,
    sendStatus,
    deleteStatus,
    messages,
    hasMore,
    sendingIds,
    failedIds,
    deletingIds,
    localAttachments,
    attachmentUrls,
  ];
}
