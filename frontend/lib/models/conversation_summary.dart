import 'package:frontend/models/message.dart';
import 'package:frontend/models/user.dart';

class ConversationSummary {
  final User otherUser;
  final Message? lastMessage;
  final int unreadCount;

  ConversationSummary({required this.otherUser, this.lastMessage, required this.unreadCount});

  factory ConversationSummary.fromJson(Map<String, dynamic> json) {
    return ConversationSummary(
      otherUser: User.fromJson(json['other_user'] as Map<String, dynamic>),
      lastMessage: json['last_message'] != null ? Message.fromJson(json['last_message'] as Map<String, dynamic>) : null,
      unreadCount: json['unread_count'] as int,
    );
  }
}
