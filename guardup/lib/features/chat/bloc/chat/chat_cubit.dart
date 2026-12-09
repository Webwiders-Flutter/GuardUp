// Named parameters cannot be private initializing formals.
// ignore_for_file: prefer_initializing_formals
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '/core/constants/app_constants.dart';
import '/core/error/api_exception.dart';
import '/core/logger/app_logger.dart';
import '/core/state/api_state.dart';
import '/core/utils/callback/async_callback.handler.dart';
import '../../data/active_chats.dart';
import '../../data/enums/conversation_reference_type.enum.dart';
import '../../data/enums/message_type.enum.dart';
import '../../data/models/chat_args.model.dart';
import '../../data/models/conversation.model.dart';
import '../../data/models/message.model.dart';
import '../../data/models/send_message_request.model.dart';
import '../../data/repositories/conversation.repository.dart';
import '../../data/repositories/message.repository.dart';
import 'chat_state.dart';

export 'chat_state.dart';

/// One open chat: loads it, pages back through history, sends, retries and
/// deletes messages, follows live changes and marks incoming messages read.
class ChatCubit extends Cubit<ChatState> {
  ChatCubit({
    required ConversationRepository conversations,
    required MessageRepository messages,
    required String userId,
    String Function()? newId,
    int pageSize = AppConstants.chatPageSize,
  }) : _conversations = conversations,
       _messages = messages,
       _userId = userId,
       _newId = newId ?? const Uuid().v4,
       _pageSize = pageSize,
       super(const ChatState());

  final ConversationRepository _conversations;
  final MessageRepository _messages;
  final String _userId;
  final String Function() _newId;
  final int _pageSize;
  final List<StreamSubscription<Object?>> _subscriptions = [];

  /// Attachment paths whose link is being requested.
  final Set<String> _signing = {};
  String? _activeId;

  /// Kept so a late response cannot bring a deleted message back.
  final Set<String> _deletedIds = {};

  /// The connection opened while history was still loading.
  bool _missedConnect = false;

  String? get _conversationId => state.conversation.dataOrNull?.id;

  /// Opens the chat. Call again to retry after a failure.
  Future<void> open(ChatArgs args) async {
    if (state.conversation.isLoading) return;
    emit(state.copyWith(conversation: const ApiState.loading()));
    try {
      final conversation = await asyncHandler(() {
        final request = args.request;
        return request != null
            ? _conversations.getOrCreate(request)
            : _conversations.getDetails(args.conversationId!);
      });
      if (isClosed) return;
      emit(state.copyWith(conversation: ApiState.success(conversation)));
      if (_activeId == null) ActiveChats.add(conversation.id);
      _activeId = conversation.id;
      _listen(conversation);
      await loadHistory();
      await _markRead();
    } on ApiException catch (e) {
      if (isClosed) return;
      emit(state.copyWith(conversation: ApiState.failure(e.message, error: e)));
    }
  }

  /// Loads the newest messages.
  Future<void> loadHistory() async {
    final id = _conversationId;
    if (id == null || state.history.isLoading) return;
    emit(state.copyWith(history: const ApiState.loading()));
    try {
      final result = await asyncHandler(
        () => _messages.getHistory(conversationId: id, pageSize: _pageSize),
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          history: const ApiState.success(null),
          messages: _merge(result.data),
          hasMore: result.hasMore,
        ),
      );
      unawaited(_signImages());
      if (_missedConnect) {
        _missedConnect = false;
        await _catchUp();
      }
    } on ApiException catch (e) {
      if (isClosed) return;
      emit(state.copyWith(history: ApiState.failure(e.message, error: e)));
    }
  }

  /// Loads the page before the oldest message on screen.
  Future<void> loadOlder() async {
    final id = _conversationId;
    if (id == null || !state.hasMore || state.olderStatus.isLoading) return;
    // `null` (the newest page) when every saved message on screen was deleted.
    final oldest = state.messages.where(_isSaved).lastOrNull?.createdAt;
    emit(state.copyWith(olderStatus: const ApiState.loading()));
    try {
      final result = await asyncHandler(
        () => _messages.getHistory(
          conversationId: id,
          pageSize: _pageSize,
          before: oldest,
        ),
      );
      if (isClosed) return;
      emit(
        state.copyWith(
          olderStatus: const ApiState.success(null),
          messages: _merge(result.data),
          hasMore: result.hasMore,
        ),
      );
      unawaited(_signImages());
    } on ApiException catch (e) {
      if (isClosed) return;
      emit(state.copyWith(olderStatus: ApiState.failure(e.message, error: e)));
    }
  }

  /// Shows [text] immediately and saves it in the background.
  Future<void> send(String text) async {
    final id = _conversationId;
    final body = text.trim();
    if (id == null || body.isEmpty || !state.canSend) return;

    final message = MessageModel(
      id: _newId(),
      conversationId: id,
      senderId: _userId,
      message: body,
      createdAt: DateTime.now().toUtc(),
    );
    emit(
      state.copyWith(
        messages: [message, ...state.messages],
        sendingIds: {...state.sendingIds, message.id},
      ),
    );
    await _deliver(message);
  }

  /// Sends a picked image or document, chosen by its extension. Other types
  /// are ignored: the picker does not offer them.
  Future<void> sendAttachment(XFile file) {
    final extension = file.name.split('.').last.toLowerCase();
    if (AppConstants.chatFileExtensions.contains(extension)) {
      return _sendAttachment(file, MessageType.file, extension);
    }
    return sendImage(file);
  }

  /// Shows the picked image immediately, then uploads and saves it.
  Future<void> sendImage(XFile file) {
    final name = file.name.toLowerCase();
    final extension = name.endsWith('.png')
        ? 'png'
        : name.endsWith('.webp')
        ? 'webp'
        : 'jpg';
    return _sendAttachment(file, MessageType.image, extension);
  }

  Future<void> _sendAttachment(
    XFile file,
    MessageType type,
    String extension,
  ) async {
    final id = _conversationId;
    if (id == null || !state.canSend) return;

    final messageId = _newId();
    final message = MessageModel(
      id: messageId,
      conversationId: id,
      senderId: _userId,
      messageType: type,
      attachmentUrl: '$id/$messageId.$extension',
      attachmentName: type.isFile ? _fileName(file) : null,
      createdAt: DateTime.now().toUtc(),
    );
    emit(
      state.copyWith(
        messages: [message, ...state.messages],
        sendingIds: {...state.sendingIds, messageId},
        localAttachments: {...state.localAttachments, messageId: file},
      ),
    );
    await _deliver(message);
  }

  /// The picked name, cut to what the database accepts.
  String _fileName(XFile file) {
    final name = file.name.trim();
    return name.length <= 255 ? name : name.substring(name.length - 255);
  }

  /// Shows a shared place immediately and saves it in the background.
  /// [address] is the label the sender picked.
  Future<void> sendLocation({
    required double latitude,
    required double longitude,
    String? address,
  }) async {
    final id = _conversationId;
    if (id == null || !state.canSend) return;

    final message = MessageModel(
      id: _newId(),
      conversationId: id,
      senderId: _userId,
      messageType: MessageType.location,
      message: address?.trim().isEmpty ?? true ? null : address!.trim(),
      latitude: latitude,
      longitude: longitude,
      createdAt: DateTime.now().toUtc(),
    );
    emit(
      state.copyWith(
        messages: [message, ...state.messages],
        sendingIds: {...state.sendingIds, message.id},
      ),
    );
    await _deliver(message);
  }

  /// Sends a failed message again.
  Future<void> retry(String messageId) async {
    if (!state.failedIds.contains(messageId) || !state.canSend) return;
    final message = state.messages.firstWhere((m) => m.id == messageId);
    emit(
      state.copyWith(
        failedIds: {...state.failedIds}..remove(messageId),
        sendingIds: {...state.sendingIds, messageId},
      ),
    );
    await _deliver(message);
  }

  /// Permanently deletes an own message, for both parties.
  Future<void> delete(String messageId) async {
    final message = state.messages.where((m) => m.id == messageId).firstOrNull;
    if (message == null || !state.canDelete(message, _userId)) return;
    emit(
      state.copyWith(
        deletingIds: {...state.deletingIds, messageId},
        deleteStatus: const ApiState.loading(),
      ),
    );
    try {
      await asyncHandler(() => _messages.deleteMessage(message));
      if (isClosed) return;
      _remove(messageId);
      emit(state.copyWith(deleteStatus: const ApiState.success(null)));
    } on ApiException catch (e) {
      if (isClosed) return;
      emit(
        state.copyWith(
          deletingIds: {...state.deletingIds}..remove(messageId),
          deleteStatus: ApiState.failure(e.message, error: e),
        ),
      );
      // The chat may have been closed meanwhile.
      await refreshConversation();
    }
  }

  /// Takes a deleted message off the screen.
  void _remove(String messageId) {
    _deletedIds.add(messageId);
    if (!state.messages.any((m) => m.id == messageId)) return;
    emit(
      state.copyWith(
        messages: state.messages.where((m) => m.id != messageId).toList(),
        sendingIds: {...state.sendingIds}..remove(messageId),
        failedIds: {...state.failedIds}..remove(messageId),
        deletingIds: {...state.deletingIds}..remove(messageId),
        localAttachments: {...state.localAttachments}..remove(messageId),
      ),
    );
    // Nothing left to scroll, so fetch the older messages now.
    if (state.messages.isEmpty) unawaited(loadOlder());
  }

  Future<void> _deliver(MessageModel message) async {
    emit(state.copyWith(sendStatus: const ApiState.loading()));
    try {
      final saved = await asyncHandler(() async {
        final image = state.localAttachments[message.id];
        if (image != null) {
          await _messages.uploadAttachment(
            path: message.attachmentUrl!,
            file: image,
          );
        }
        return _messages.send(
          SendMessageRequest(
            id: message.id,
            conversationId: message.conversationId,
            senderId: message.senderId,
            messageType: message.messageType,
            message: message.message,
            attachmentUrl: message.attachmentUrl,
            attachmentName: message.attachmentName,
            latitude: message.latitude,
            longitude: message.longitude,
          ),
        );
      });
      if (isClosed) return;
      _confirm(saved);
      emit(state.copyWith(sendStatus: const ApiState.success(null)));
    } on ApiException catch (e) {
      if (isClosed) return;
      // Realtime may already have confirmed it.
      if (!state.sendingIds.contains(message.id)) return;
      emit(
        state.copyWith(
          sendingIds: {...state.sendingIds}..remove(message.id),
          failedIds: {...state.failedIds, message.id},
          sendStatus: ApiState.failure(e.message, error: e),
        ),
      );
      // The chat may have been closed meanwhile.
      await refreshConversation();
    }
  }

  /// Adds a message that is saved on the server.
  void _confirm(MessageModel saved) {
    final sendingIds = {...state.sendingIds}..remove(saved.id);
    final failedIds = {...state.failedIds}..remove(saved.id);
    emit(
      state.copyWith(
        messages: _merge([saved], sendingIds: sendingIds, failedIds: failedIds),
        sendingIds: sendingIds,
        failedIds: failedIds,
      ),
    );
    unawaited(_signImages());
  }

  /// Requests links for attachments that were not picked on this device.
  Future<void> _signImages() async {
    final paths = [
      for (final message in state.messages)
        if (message.attachmentUrl != null &&
            !state.localAttachments.containsKey(message.id) &&
            !state.attachmentUrls.containsKey(message.attachmentUrl))
          message.attachmentUrl!,
    ].where(_signing.add).toList();

    await Future.wait(
      paths.map((path) async {
        try {
          final url = await asyncHandler(
            () => _messages.getAttachmentUrl(path),
          );
          if (!isClosed) {
            emit(
              state.copyWith(
                attachmentUrls: {...state.attachmentUrls, path: url},
              ),
            );
          }
        } on ApiException catch (e) {
          // Tried again the next time the messages change.
          AppLogger.w(
            'Failed to open an attachment: ${e.message}',
            tag: 'ChatCubit',
          );
        } finally {
          _signing.remove(path);
        }
      }),
    );
  }

  /// [incoming] saved messages combined with the ones on screen, without
  /// duplicates: unsaved ones first, then newest first.
  List<MessageModel> _merge(
    List<MessageModel> incoming, {
    Set<String>? sendingIds,
    Set<String>? failedIds,
  }) {
    final unsavedIds = {
      ...sendingIds ?? state.sendingIds,
      ...failedIds ?? state.failedIds,
    }..removeAll(incoming.map((m) => m.id));
    final byId = {
      for (final m in state.messages) m.id: m,
      for (final m in incoming) m.id: m,
    }..removeWhere((id, _) => _deletedIds.contains(id));
    final unsaved = byId.values.where((m) => unsavedIds.contains(m.id)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final saved = byId.values.where((m) => !unsavedIds.contains(m.id)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return [...unsaved, ...saved];
  }

  bool _isSaved(MessageModel message) =>
      !state.sendingIds.contains(message.id) &&
      !state.failedIds.contains(message.id);

  void _listen(ConversationModel conversation) {
    _cancelSubscriptions();
    _subscriptions.addAll([
      _messages.watch(conversation.id).listen(_onMessage),
      _messages.watchDeleted().listen(_remove),
      _conversations
          .watchChanges(conversationId: conversation.id)
          .listen((_) => refreshConversation()),
      if (conversation.referenceType == ConversationReferenceType.booking)
        _conversations
            .watchBooking(conversation.referenceId)
            .listen((_) => refreshConversation()),
    ]);
  }

  Future<void> _onMessage(MessageModel? message) async {
    if (message == null) return _catchUp();
    _confirm(message);
    if (message.senderId != _userId) await _markRead();
  }

  /// Fetches the newest page again after the connection (re)opens.
  Future<void> _catchUp() async {
    final id = _conversationId;
    if (id == null) return;
    if (!state.history.isSuccess) {
      _missedConnect = true;
      return;
    }
    final shown = state.messages.where(_isSaved).toList();
    try {
      final result = await asyncHandler(
        () => _messages.getHistory(conversationId: id, pageSize: _pageSize),
      );
      if (isClosed) return;
      // Messages inside the fetched range but not returned were deleted.
      final fetched = {for (final message in result.data) message.id};
      for (final message in shown) {
        if (!fetched.contains(message.id) &&
            (!result.hasMore ||
                message.createdAt.isAfter(result.data.last.createdAt))) {
          _remove(message.id);
        }
      }
      for (final message in result.data.reversed) {
        _confirm(message);
      }
      await _markRead();
    } on ApiException catch (e) {
      AppLogger.w('Failed to catch up: ${e.message}', tag: 'ChatCubit');
    }
  }

  /// Reloads the conversation, e.g. after something changed whether it is open.
  Future<void> refreshConversation() async {
    final id = _conversationId;
    if (id == null) return;
    try {
      final conversation = await asyncHandler(
        () => _conversations.getDetails(id),
      );
      if (isClosed) return;
      emit(state.copyWith(conversation: ApiState.success(conversation)));
    } on ApiException catch (e) {
      AppLogger.w('Failed to refresh the chat: ${e.message}', tag: 'ChatCubit');
    }
  }

  Future<void> _markRead() async {
    final id = _conversationId;
    if (id == null || isClosed) return;
    try {
      await asyncHandler(() => _conversations.markRead(id));
    } on ApiException catch (e) {
      AppLogger.w('Failed to mark as read: ${e.message}', tag: 'ChatCubit');
    }
  }

  void _cancelSubscriptions() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
  }

  @override
  Future<void> close() {
    final activeId = _activeId;
    if (activeId != null) ActiveChats.remove(activeId);
    _cancelSubscriptions();
    return super.close();
  }
}
