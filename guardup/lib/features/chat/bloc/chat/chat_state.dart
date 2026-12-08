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
    this.messages = const [],
    this.hasMore = false,
    this.sendingIds = const {},
    this.failedIds = const {},
    this.localImages = const {},
    this.imageUrls = const {},
  });

  final ApiState<ConversationModel> conversation;

  /// First load of the messages.
  final ApiState<void> history;

  /// Loading of older messages.
  final ApiState<void> olderStatus;

  /// Result of the last send attempt, for one-off error messages.
  final ApiState<void> sendStatus;

  /// Newest first. Messages not saved yet come before the saved ones.
  final List<MessageModel> messages;
  final bool hasMore;
  final Set<String> sendingIds;
  final Set<String> failedIds;

  /// Images picked on this device, by message id.
  final Map<String, XFile> localImages;

  /// Temporary links to the other images, by `attachment_url` path.
  final Map<String, String> imageUrls;

  /// Sending is allowed only once the conversation is known to be open.
  bool get canSend => conversation.dataOrNull?.isReadOnly == false;

  ChatState copyWith({
    ApiState<ConversationModel>? conversation,
    ApiState<void>? history,
    ApiState<void>? olderStatus,
    ApiState<void>? sendStatus,
    List<MessageModel>? messages,
    bool? hasMore,
    Set<String>? sendingIds,
    Set<String>? failedIds,
    Map<String, XFile>? localImages,
    Map<String, String>? imageUrls,
  }) => ChatState(
    conversation: conversation ?? this.conversation,
    history: history ?? this.history,
    olderStatus: olderStatus ?? this.olderStatus,
    sendStatus: sendStatus ?? this.sendStatus,
    messages: messages ?? this.messages,
    hasMore: hasMore ?? this.hasMore,
    sendingIds: sendingIds ?? this.sendingIds,
    failedIds: failedIds ?? this.failedIds,
    localImages: localImages ?? this.localImages,
    imageUrls: imageUrls ?? this.imageUrls,
  );

  @override
  List<Object?> get props => [
    conversation,
    history,
    olderStatus,
    sendStatus,
    messages,
    hasMore,
    sendingIds,
    failedIds,
    localImages,
    imageUrls,
  ];
}
