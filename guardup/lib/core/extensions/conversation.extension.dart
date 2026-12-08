import '/features/chat/data/models/conversation.model.dart';
import '/features/chat/data/models/message.model.dart';

extension ConversationModelX on ConversationModel {
  /// Unread messages for [userId], one of the two parties.
  int unreadCountFor(String userId) =>
      userId == customerId ? customerUnreadCount : providerUnreadCount;

  /// Whether the other party has read [message], sent by [userId].
  bool isReadByPeer(MessageModel message, String userId) =>
      _isReadByPeerAt(message.createdAt, userId);

  /// Whether the other party has read the last message, sent by [userId].
  bool isLastMessageReadByPeer(String userId) {
    final sentAt = lastMessageAt;
    return sentAt != null && _isReadByPeerAt(sentAt, userId);
  }

  bool _isReadByPeerAt(DateTime sentAt, String userId) {
    final readAt = userId == customerId
        ? providerLastReadAt
        : customerLastReadAt;
    return readAt != null && !readAt.isBefore(sentAt);
  }
}
