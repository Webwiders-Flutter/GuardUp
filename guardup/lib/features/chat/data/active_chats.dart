/// Conversations currently open on screen, so a push about one of them is not
/// shown or opened a second time.
abstract final class ActiveChats {
  static final List<String> _ids = [];

  static void add(String conversationId) => _ids.add(conversationId);

  static void remove(String conversationId) => _ids.remove(conversationId);

  static bool contains(String conversationId) => _ids.contains(conversationId);
}
