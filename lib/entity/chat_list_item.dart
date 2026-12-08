//AI健康页面列表item
class ChatListItem {
  ChatItemType? type;
  String? avatarUrl;
  String? title;
  int? notifyCount;
  String? content;
  String? time;
}

enum ChatItemType {aiAssistant, weeklyReport, doctorAvatar }