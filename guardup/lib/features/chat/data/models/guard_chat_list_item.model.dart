/// Data representation for a bodyguard operative conversation item.
class GuardChatListItem {
  final String id;
  final String name;
  final String avatarUrl;
  final bool isVerified;
  final String time;
  final String missionTag;
  final bool hasActiveDot;
  final bool isActiveEscort;
  final bool isDoubleCheck;
  final bool isGreenCheck;
  final String lastMessage;

  const GuardChatListItem({
    required this.id,
    required this.name,
    required this.avatarUrl,
    required this.isVerified,
    required this.time,
    required this.missionTag,
    this.hasActiveDot = false,
    this.isActiveEscort = false,
    this.isDoubleCheck = false,
    this.isGreenCheck = false,
    required this.lastMessage,
  });
}
